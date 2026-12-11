'use strict';

const { AssessmentValidationError } = require('./_assessment_validation');
const { prepareVersion } = require('./_form_publication');
const { applySections } = require('./_form_sections');

function requireValue(condition, message) {
  if (!condition) throw new AssessmentValidationError(message);
}

function requiredText(value, label) {
  requireValue(typeof value === 'string' && value.trim().length > 0 &&
    value.length <= 150, `${label} is required and must be at most 150 characters.`);
  return value.trim();
}

function prepareDraftQuestions(questions) {
  requireValue(Array.isArray(questions) && questions.length > 0 && questions.length <= 100,
    'Add at least one question before publishing.');
  const preparedQuestions = questions.map((question, index) => {
    requireValue(question && typeof question === 'object' && !Array.isArray(question),
      'Evaluation question is invalid.');
    const result = {
      id: `q${index + 1}`,
      prompt: question.prompt,
      type: question.type,
      required: question.required,
    };
    if (typeof question.sectionId === 'string' && question.sectionId) {
      result.sectionId = question.sectionId;
    }
    if (typeof question.key === 'string' && question.key) result.key = question.key;
    if (['multipleChoice', 'checkboxes', 'dropdown'].includes(question.type)) {
      requireValue(typeof question.choices === 'string' && question.choices.length <= 12000,
        'Question choices are invalid.');
      result.choices = question.choices.split('\n').map((choice) => choice.trim())
        .filter(Boolean).map((label, choiceIndex) => ({
          id: `c${choiceIndex + 1}`, label, isCorrect: false,
        }));
    } else if (question.type === 'linearScale') {
      result.scaleMin = 1;
      result.scaleMax = 5;
    }
    return result;
  });
  return preparedQuestions;
}

function evaluationVersion(draft, startAt, deadlineAt, number) {
  requireValue(draft && typeof draft === 'object' && !Array.isArray(draft),
    'Evaluation draft is invalid.');
  const teacher = {
    teacherName: requiredText(draft.instructor, 'Teacher name'),
    teacherCode: requiredText(draft.teacherCode, 'Teacher code'),
    subjectName: requiredText(draft.subject, 'Subject'),
    subjectCode: requiredText(draft.subjectCode, 'Subject code'),
    collegeDepartment: requiredText(draft.department, 'Department'),
  };
  const assignedDepartment = requiredText(draft.assignedDepartment, 'Assigned department');
  requireValue(assignedDepartment === draft.assignedDepartment,
    'Assigned department must match the student college exactly.');
  let questions = draft.structuredQuestions;
  if (questions === undefined) {
    requireValue(typeof draft.questions === 'string', 'Evaluation questions are invalid.');
    questions = draft.questions.split('\n').map((line) => line.trim())
      .filter(Boolean).map((prompt) => ({
        prompt, type: 'linearScale', required: false, choices: '',
      }));
  }
  const prepared = applySections(prepareDraftQuestions(questions), draft.sections);
  const versions = prepareVersion({
    title: draft.title,
    description: '',
    instructions: '',
    scoringEnabled: false,
    eligibleYears: draft.eligibleYears,
    startAt,
    deadlineAt,
    questions: prepared.questions,
    sections: prepared.sections,
  }, 'evaluation', number);
  versions.privateVersion.teacher = teacher;
  versions.publicVersion.teacher = teacher;
  versions.privateVersion.assignedDepartment = assignedDepartment;
  versions.publicVersion.assignedDepartment = assignedDepartment;
  return versions;
}

// Called only by a server after Guidance authorization. All records for a
// published version are committed together; older responses remain intact.
async function publishEvaluation({ db, draftId, expectedVersion, eligibleYears, startAt, deadlineAt, now, serverTimestamp, authorize }) {
  requireValue(typeof draftId === 'string' && /^[A-Za-z0-9_-]{1,98}$/.test(draftId) &&
    Number.isSafeInteger(expectedVersion) && expectedVersion >= 0 &&
    typeof now === 'function' && typeof serverTimestamp === 'function',
  'Publication request is invalid.');
  const formId = `e_${draftId}`;
  const draftRef = db.collection('evaluationDrafts').doc(draftId);
  const formRef = db.collection('forms').doc(formId);
  const publicRef = db.collection('publishedForms').doc(formId);
  return db.runTransaction(async (tx) => {
    if (authorize) await authorize(tx);
    const [draftSnapshot, formSnapshot] = await Promise.all([tx.get(draftRef), tx.get(formRef)]);
    requireValue(draftSnapshot.exists && draftSnapshot.data().archived === false &&
      draftSnapshot.data().deleted !== true,
      'Evaluation draft is unavailable or archived.');
    if (eligibleYears !== undefined) {
      const actual = draftSnapshot.data().eligibleYears;
      requireValue(Array.isArray(eligibleYears) && Array.isArray(actual) &&
        eligibleYears.length === actual.length &&
        eligibleYears.every((year) => actual.includes(year)) &&
        new Set(eligibleYears).size === eligibleYears.length,
      'Year assignments changed. Reload the evaluation before publishing.');
    }
    const previous = formSnapshot.exists ? formSnapshot.data() : null;
    requireValue(!previous || (previous.kind === 'evaluation' && previous.draftId === draftId &&
      Number.isSafeInteger(previous.version) && previous.version >= 0),
    'Existing evaluation record is invalid.');
    requireValue((previous ? previous.version : 0) === expectedVersion,
      'This evaluation changed. Reload before publishing.');
    const number = expectedVersion + 1;
    const versionRef = formRef.collection('versions').doc(String(number));
    const versionSnapshot = await tx.get(versionRef);
    requireValue(!versionSnapshot.exists, 'This version already exists.');
    const { privateVersion, publicVersion } =
      evaluationVersion(draftSnapshot.data(), startAt, deadlineAt, number);
    const identity = privateVersion.teacher;
    requireValue(/^[A-Z0-9_-]{1,100}$/.test(identity.teacherCode),
      'Select a teacher and subject from the directory.');
    const teacherSnapshot = await tx.get(db.collection('teacherDirectory').doc(identity.teacherCode));
    const teacherRecord = teacherSnapshot.exists ? teacherSnapshot.data() : null;
    requireValue(teacherRecord && teacherRecord.deleted === false &&
      teacherRecord.code === identity.teacherCode &&
      teacherRecord.name === identity.teacherName &&
      teacherRecord.department === identity.collegeDepartment &&
      teacherRecord.subjects && teacherRecord.subjects[identity.subjectCode] === identity.subjectName,
    'Teacher or subject details changed. Select them again from the directory.');
    if (expectedVersion > 0) {
      const oldVersion = await tx.get(formRef.collection('versions').doc(String(expectedVersion)));
      requireValue(oldVersion.exists && oldVersion.data().teacher,
        'Previous evaluation identity is unavailable.');
      const oldTeacher = oldVersion.data().teacher;
      requireValue(typeof oldTeacher.teacherCode === 'string' && typeof oldTeacher.subjectCode === 'string' &&
        oldTeacher.teacherCode.trim().toUpperCase() === privateVersion.teacher.teacherCode.trim().toUpperCase() &&
        oldTeacher.subjectCode.trim().toUpperCase() === privateVersion.teacher.subjectCode.trim().toUpperCase(),
      'A published evaluation cannot be reassigned to another teacher or subject. Create a new evaluation.');
    }
    const currentTime = now();
    requireValue(Number.isSafeInteger(currentTime) && deadlineAt > currentTime,
      'The deadline must be in the future.');
    tx.set(versionRef, { ...privateVersion, publishedAt: serverTimestamp() });
    tx.set(publicRef, {
      ...publicVersion, kind: 'evaluation', published: true, publishedAt: serverTimestamp(),
    });
    tx.set(formRef, {
      kind: 'evaluation', draftId, version: number, published: true,
      archived: false, updatedAt: serverTimestamp(),
    });
    return { formId, version: number };
  });
}

module.exports = { evaluationVersion, publishEvaluation, prepareDraftQuestions };
