'use strict';

const { AssessmentValidationError, validateAnswers } = require('./_assessment_validation');
const { teacherSnapshot } = require('./_teacher');

function requireValue(condition, message) {
  if (!condition) throw new AssessmentValidationError(message);
}

function text(value, maxLength, required, label) {
  requireValue(typeof value === 'string' && value.length <= maxLength &&
    (!required || value.trim().length > 0), `${label} is invalid.`);
  return value.trim();
}

function prepareVersion(draft, kind, number) {
  requireValue(draft && typeof draft === 'object' && !Array.isArray(draft),
    'Form draft is invalid.');
  requireValue(kind === 'assessment' || kind === 'evaluation', 'Form type is invalid.');
  requireValue(Number.isSafeInteger(number) && number > 0, 'Form version is invalid.');
  const title = text(draft.title, 150, true, 'Title');
  const description = text(draft.description, 4000, false, 'Description');
  const instructions = text(draft.instructions, 4000, false, 'Instructions');
  requireValue(typeof draft.scoringEnabled === 'boolean' &&
    (kind !== 'evaluation' || draft.scoringEnabled === false), 'Scoring configuration is invalid.');
  requireValue(Array.isArray(draft.eligibleYears) && draft.eligibleYears.length > 0 &&
    draft.eligibleYears.every((year) => Number.isInteger(year) && year >= 1 && year <= 5) &&
    new Set(draft.eligibleYears).size === draft.eligibleYears.length,
  'Select at least one valid year level.');
  requireValue(Number.isSafeInteger(draft.startAt) && Number.isSafeInteger(draft.deadlineAt) &&
    draft.startAt < draft.deadlineAt, 'Availability dates are invalid.');

  validateAnswers(draft, {});
  const privateQuestions = [];
  const publicQuestions = [];
  for (const question of draft.questions) {
    const prompt = text(question.prompt, 1000, true, 'Question');
    const common = { id: question.id, type: question.type, prompt, required: question.required };
    if (question.sectionId) common.sectionId = question.sectionId;
    if (['multipleChoice', 'checkboxes', 'dropdown'].includes(question.type)) {
      const labels = new Set();
      const choices = question.choices.map((choice) => {
        const label = text(choice.label, 500, true, 'Choice');
        requireValue(!labels.has(label), 'Choice labels must be unique within a question.');
        labels.add(label);
        return { id: choice.id, label, isCorrect: choice.isCorrect };
      });
      privateQuestions.push({ ...common, choices, points: draft.scoringEnabled ? question.points : 0 });
      publicQuestions.push({ ...common, choices: choices.map(({ id, label }) => ({ id, label })) });
    } else if (question.type === 'linearScale') {
      const scale = { scaleMin: question.scaleMin, scaleMax: question.scaleMax };
      privateQuestions.push({ ...common, ...scale });
      publicQuestions.push({ ...common, ...scale });
    } else {
      privateQuestions.push(common);
      publicQuestions.push(common);
    }
  }
  const sectionPart = draft.sections === undefined ? {} : { sections: draft.sections };
  const common = {
    number, title, description, instructions,
    eligibleYears: [...draft.eligibleYears], startAt: draft.startAt, deadlineAt: draft.deadlineAt,
  };
  return {
    privateVersion: { ...common, ...sectionPart, scoringEnabled: draft.scoringEnabled, questions: privateQuestions },
    publicVersion: { ...common, ...sectionPart, questions: publicQuestions },
  };
}

// Publish and catalogue updates happen in the same transaction. The catalogue
// is separate so Firestore reads can never expose scoring keys to students.
async function publishForm({ db, formId, now, serverTimestamp }) {
  requireValue(typeof formId === 'string' && /^[A-Za-z0-9_-]{1,100}$/.test(formId) &&
    typeof now === 'function' && typeof serverTimestamp === 'function', 'Publication request is invalid.');
  const formRef = db.collection('forms').doc(formId);
  const publicRef = db.collection('publishedForms').doc(formId);
  return db.runTransaction(async (tx) => {
    const formSnapshot = await tx.get(formRef);
    requireValue(formSnapshot.exists, 'Form was not found.');
    const form = formSnapshot.data();
    requireValue(form.archived !== true, 'Restore the form before publishing.');
    const currentVersion = form.version;
    requireValue(Number.isSafeInteger(currentVersion) && currentVersion >= 0,
      'Form version is invalid.');
    const number = currentVersion + 1;
    const { privateVersion, publicVersion } = prepareVersion(form.draft, form.kind, number);
    const currentTime = now();
    requireValue(Number.isSafeInteger(currentTime) && publicVersion.deadlineAt > currentTime,
      'The deadline must be in the future.');
    const versionRef = formRef.collection('versions').doc(String(number));
    const versionSnapshot = await tx.get(versionRef);
    requireValue(!versionSnapshot.exists, 'This version already exists.');
    if (form.kind === 'evaluation') {
      const teacherId = form.draft.teacherId;
      requireValue(typeof teacherId === 'string' && /^[A-Za-z0-9_-]{1,100}$/.test(teacherId),
        'Select a teacher assignment.');
      const teacherRef = db.collection('teacherAssignments').doc(teacherId);
      const teacher = await tx.get(teacherRef);
      requireValue(teacher.exists, 'The teacher assignment was not found.');
      const snapshot = teacherSnapshot(teacherId, teacher.data());
      requireValue(publicVersion.eligibleYears.length === 1 &&
        publicVersion.eligibleYears[0] === snapshot.assignedYearLevel,
      'The assigned year must match the teacher assignment.');
      privateVersion.teacher = snapshot;
      publicVersion.teacher = snapshot;
    } else if (form.draft.categoryId != null && form.draft.categoryId !== '') {
      const categoryId = form.draft.categoryId;
      requireValue(typeof categoryId === 'string' && /^[A-Za-z0-9_-]{1,100}$/.test(categoryId),
        'Select a valid assessment category.');
      const category = await tx.get(db.collection('assessmentCategories').doc(categoryId));
      requireValue(category.exists && category.data().archived === false,
        'The assessment category is not available.');
      const name = text(category.data().name, 150, true, 'Category name');
      privateVersion.category = { id: categoryId, name };
      publicVersion.category = { id: categoryId, name };
    }
    tx.set(versionRef, { ...privateVersion, publishedAt: serverTimestamp() });
    tx.set(publicRef, {
      ...publicVersion, kind: form.kind, published: true, publishedAt: serverTimestamp(),
    });
    tx.update(formRef, { version: number, published: true, updatedAt: serverTimestamp() });
    return number;
  });
}

module.exports = { prepareVersion, publishForm };
