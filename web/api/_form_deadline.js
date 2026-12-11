'use strict';

const { AssessmentValidationError } = require('./_assessment_validation');

async function updateFormDeadline({ db, kind, draftId, expectedVersion, deadlineAt, now, serverTimestamp, authorize }) {
  if (!['assessment', 'evaluation'].includes(kind) ||
      typeof draftId !== 'string' || !/^[A-Za-z0-9_-]{1,98}$/.test(draftId) ||
      !Number.isSafeInteger(expectedVersion) || expectedVersion < 1 ||
      !Number.isSafeInteger(deadlineAt) || typeof now !== 'function' ||
      !Number.isSafeInteger(now()) || deadlineAt <= now() ||
      typeof serverTimestamp !== 'function') {
    throw new AssessmentValidationError('Choose a future deadline.');
  }
  const formId = `${kind === 'assessment' ? 'a' : 'e'}_${draftId}`;
  const draftRef = db.collection(kind === 'assessment' ? 'assessmentDrafts' : 'evaluationDrafts').doc(draftId);
  const formRef = db.collection('forms').doc(formId);
  const versionRef = formRef.collection('versions').doc(String(expectedVersion));
  const publicRef = db.collection('publishedForms').doc(formId);
  return db.runTransaction(async (tx) => {
    if (authorize) await authorize(tx);
    const [draft, form, version, published] = await Promise.all([
      tx.get(draftRef), tx.get(formRef), tx.get(versionRef), tx.get(publicRef),
    ]);
    if (!draft.exists || draft.data().archived === true || draft.data().deleted === true || draft.data().deleting === true ||
        !form.exists || form.data().kind !== kind || form.data().draftId !== draftId ||
        form.data().version !== expectedVersion || form.data().published !== true ||
        form.data().archived === true || !version.exists ||
        version.data().number !== expectedVersion || !published.exists ||
        published.data().published !== true || published.data().number !== expectedVersion ||
        published.data().kind !== kind || published.data().deadlineAt !== version.data().deadlineAt ||
        !Number.isSafeInteger(version.data().startAt) || deadlineAt <= version.data().startAt ||
        deadlineAt <= now()) {
      throw new AssessmentValidationError('The published form changed or the deadline is invalid. Reload and try again.');
    }
    tx.update(versionRef, { deadlineAt });
    tx.update(publicRef, { deadlineAt });
    tx.update(formRef, { updatedAt: serverTimestamp() });
    return { formId, version: expectedVersion, action: 'deadline', deadlineAt };
  });
}

module.exports = { updateFormDeadline };
