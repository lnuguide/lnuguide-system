'use strict';
const assert = require('node:assert/strict');
const admin = require('firebase-admin');
const { changeFormState, permanentlyDeleteForm } = require('../web/api/_form_lifecycle');

async function main() {
  if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error('Firestore emulator is required.');
  admin.initializeApp({ projectId: 'demo-lnu' });
  const db = admin.firestore();
  const serverTimestamp = () => admin.firestore.FieldValue.serverTimestamp();
  for (const kind of ['assessment', 'evaluation']) {
    const formId = `${kind === 'assessment' ? 'a' : 'e'}_trash_test`;
    const drafts = kind === 'assessment' ? 'assessmentDrafts' : 'evaluationDrafts';
    const draft = db.collection(drafts).doc('trash_test');
    const form = db.collection('forms').doc(formId);
    const publicForm = db.collection('publishedForms').doc(formId);
    await draft.set({ title: 'Trash test', archived: false });
    await form.set({ kind, draftId: 'trash_test', version: 1, published: true });
    await publicForm.set({ number: 1, published: true, eligibleYears: [1] });
    await form.collection('versions').doc('1').set({ number: 1 });
    await form.collection('versions').doc('1').collection('responses').doc('student').set({
      status: 'submitted', answers: { q1: 'actual answer' },
    });
    const args = { db, kind, draftId: 'trash_test', expectedVersion: 1, serverTimestamp };
    await changeFormState({ ...args, action: 'delete' });
    assert.equal((await publicForm.get()).data().published, false);
    await changeFormState({ ...args, action: 'restore' });
    assert.equal((await publicForm.get()).data().published, true);
    assert.equal((await form.collection('versions').doc('1').collection('responses').doc('student').get()).data().answers.q1, 'actual answer');
    await changeFormState({ ...args, action: 'delete' });
    await permanentlyDeleteForm(args);
    assert.equal((await draft.get()).exists, false);
    assert.equal((await form.get()).exists, false);
    assert.equal((await publicForm.get()).exists, false);
    assert.equal((await form.collection('versions').doc('1').collection('responses').doc('student').get()).exists, false);
  }
  console.log('Trash restore and recursive permanent deletion passed.');
}
main().catch((error) => { console.error(error); process.exitCode = 1; });
