'use strict';

const { AssessmentValidationError } = require('./_assessment_validation');

async function changeFormState({ db, kind, draftId, expectedVersion, action, serverTimestamp, authorize }) {
  if (!['assessment', 'evaluation'].includes(kind) ||
      typeof draftId !== 'string' || !/^[A-Za-z0-9_-]{1,98}$/.test(draftId) ||
      !Number.isSafeInteger(expectedVersion) || expectedVersion < 0 ||
      !['archive', 'unpublish', 'draft', 'delete', 'restore'].includes(action) ||
      typeof serverTimestamp !== 'function') {
    throw new AssessmentValidationError('Form action is invalid.');
  }
  const formId = `${kind === 'assessment' ? 'a' : 'e'}_${draftId}`;
  const draftRef = db.collection(kind === 'assessment' ? 'assessmentDrafts' : 'evaluationDrafts').doc(draftId);
  const formRef = db.collection('forms').doc(formId);
  const publicRef = db.collection('publishedForms').doc(formId);
  return db.runTransaction(async (tx) => {
    if (authorize) await authorize(tx);
    const [draftSnapshot, formSnapshot, publicSnapshot] =
      await Promise.all([tx.get(draftRef), tx.get(formRef), tx.get(publicRef)]);
    if (!draftSnapshot.exists) throw new AssessmentValidationError('Form was not found.');
    const draft = draftSnapshot.data();
    const form = formSnapshot.exists ? formSnapshot.data() : null;
    const publicForm = publicSnapshot.exists ? publicSnapshot.data() : null;
    if ((form && (form.kind !== kind || form.draftId !== draftId ||
        !Number.isSafeInteger(form.version) || form.version < 1)) ||
        (form ? form.version : 0) !== expectedVersion ||
        (publicForm && (!form || publicForm.number !== form.version)) ||
        (form && form.published === true && (!publicForm || publicForm.published !== true))) {
      throw new AssessmentValidationError('The form changed or is inconsistent. Reload and try again.');
    }
    if (draft.deleting === true) {
      throw new AssessmentValidationError('Permanent deletion is in progress.');
    }
    if (draft.deleted === true && action !== 'draft' && action !== 'restore') {
      throw new AssessmentValidationError('Restore the deleted form first.');
    }
    if (action === 'restore' && draft.deleted !== true) {
      throw new AssessmentValidationError('The form is not in Trash.');
    }
    if (action === 'unpublish' && (!form || form.published !== true)) {
      throw new AssessmentValidationError('The form is not published.');
    }
    const previous = draft.trashPrevious;
    const restoring = action === 'restore';
    const restorePublished = restoring && previous && previous.published === true;
    if (restorePublished && (!form || !publicForm)) {
      throw new AssessmentValidationError('The previous published version is unavailable.');
    }
    const archived = restoring ? previous?.archived === true : action === 'archive';
    const published = restorePublished;
    tx.update(draftRef, {
      archived,
      deleted: action === 'delete',
      ...(action === 'delete' ? { trashPrevious: {
        archived: draft.archived === true,
        published: form?.published === true,
        status: form?.status || null,
      } } : {}),
      updatedAt: serverTimestamp(),
    });
    if (form) tx.update(formRef, {
      published, archived,
      deleted: action === 'delete',
      status: restoring ? (previous?.status || (published ? 'published' : archived ? 'archived' : 'draft')) :
        action === 'unpublish' ? 'unpublished' : action === 'draft' ? 'draft' :
          action === 'archive' ? 'archived' : 'deleted',
      updatedAt: serverTimestamp(),
    });
    if (publicForm) tx.update(publicRef, { published });
    return { formId, version: expectedVersion, action };
  });
}

async function permanentlyDeleteForm({ db, kind, draftId, expectedVersion, serverTimestamp, authorize }) {
  if (!['assessment', 'evaluation'].includes(kind) ||
      typeof draftId !== 'string' || !/^[A-Za-z0-9_-]{1,98}$/.test(draftId) ||
      !Number.isSafeInteger(expectedVersion) || expectedVersion < 0 ||
      typeof serverTimestamp !== 'function') {
    throw new AssessmentValidationError('Permanent deletion request is invalid.');
  }
  const formId = `${kind === 'assessment' ? 'a' : 'e'}_${draftId}`;
  const draftRef = db.collection(kind === 'assessment' ? 'assessmentDrafts' : 'evaluationDrafts').doc(draftId);
  const formRef = db.collection('forms').doc(formId);
  const publicRef = db.collection('publishedForms').doc(formId);
  await db.runTransaction(async (tx) => {
    if (authorize) await authorize(tx);
    const [draft, form] = await Promise.all([tx.get(draftRef), tx.get(formRef)]);
    if (!draft.exists || draft.data().deleted !== true) {
      throw new AssessmentValidationError('Move the form to Trash before permanent deletion.');
    }
    if (form.exists && (form.data().kind !== kind || form.data().draftId !== draftId ||
        form.data().version !== expectedVersion || form.data().published !== false)) {
      throw new AssessmentValidationError('The form changed. Reload before deleting.');
    }
    if (!form.exists && !draft.data().deleting && expectedVersion !== 0) {
      throw new AssessmentValidationError('The form changed. Reload before deleting.');
    }
    tx.update(draftRef, { deleting: true, updatedAt: serverTimestamp() });
  });
  // Keep the tombstone until every nested response and version has been deleted;
  // a failed attempt can safely be retried from Trash.
  await db.recursiveDelete(formRef);
  await publicRef.delete();
  await draftRef.delete();
  return { formId, version: expectedVersion, action: 'destroy' };
}

module.exports = { changeFormState, permanentlyDeleteForm };
