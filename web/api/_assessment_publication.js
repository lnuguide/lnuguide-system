'use strict';

const { AssessmentValidationError } = require('./_assessment_validation');
const { prepareVersion } = require('./_form_publication');
const { prepareDraftQuestions } = require('./_evaluation_publication');
const { applySections } = require('./_form_sections');

async function publishAssessment({ db, draftId, expectedVersion, eligibleYears, startAt, deadlineAt, now, serverTimestamp, authorize }) {
  if (typeof draftId !== 'string' || !/^[A-Za-z0-9_-]{1,98}$/.test(draftId) ||
      !Number.isSafeInteger(expectedVersion) || expectedVersion < 0 ||
      typeof now !== 'function' || typeof serverTimestamp !== 'function') {
    throw new AssessmentValidationError('Publication request is invalid.');
  }
  const formId = `a_${draftId}`;
  const draftRef = db.collection('assessmentDrafts').doc(draftId);
  const formRef = db.collection('forms').doc(formId);
  const publicRef = db.collection('publishedForms').doc(formId);
  return db.runTransaction(async (tx) => {
    if (authorize) await authorize(tx);
    const [draftSnap, formSnap] = await Promise.all([tx.get(draftRef), tx.get(formRef)]);
    if (!draftSnap.exists || draftSnap.data().archived !== false || draftSnap.data().deleted === true) {
      throw new AssessmentValidationError('Assessment draft is unavailable or archived.');
    }
    const previous = formSnap.exists ? formSnap.data() : null;
    if ((previous && (previous.kind !== 'assessment' || previous.draftId !== draftId ||
        !Number.isSafeInteger(previous.version) || previous.version < 0)) ||
        (previous ? previous.version : 0) !== expectedVersion) {
      throw new AssessmentValidationError('This assessment changed. Reload before publishing.');
    }
    const number = expectedVersion + 1;
    const versionRef = formRef.collection('versions').doc(String(number));
    if ((await tx.get(versionRef)).exists) {
      throw new AssessmentValidationError('This version already exists.');
    }
    const draft = draftSnap.data();
    const prepared = applySections(prepareDraftQuestions(draft.questions), draft.sections);
    const { privateVersion, publicVersion } = prepareVersion({
      title: draft.title, description: draft.description, instructions: draft.instructions,
      scoringEnabled: false, eligibleYears, startAt, deadlineAt,
      questions: prepared.questions, sections: prepared.sections,
    }, 'assessment', number);
    if (!Number.isSafeInteger(now()) || deadlineAt <= now()) {
      throw new AssessmentValidationError('The deadline must be in the future.');
    }
    tx.set(versionRef, { ...privateVersion, publishedAt: serverTimestamp() });
    tx.set(publicRef, { ...publicVersion, kind: 'assessment', published: true, publishedAt: serverTimestamp() });
    tx.set(formRef, { kind: 'assessment', draftId, version: number, published: true,
      archived: false, updatedAt: serverTimestamp() });
    return { formId, version: number };
  });
}

module.exports = { publishAssessment };
