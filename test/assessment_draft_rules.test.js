'use strict';

const fs = require('fs');
const { initializeTestEnvironment, assertFails, assertSucceeds } = require('@firebase/rules-unit-testing');
const { doc, getDoc, setDoc, updateDoc, deleteDoc, serverTimestamp } = require('firebase/firestore');

async function main() {
  const env = await initializeTestEnvironment({
    projectId: 'demo-lnu', firestore: { rules: fs.readFileSync(process.argv[2], 'utf8') },
  });
  try {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'staff/g@gmail.com'), { uid: 'g', active: true, role: 'guidance_personnel' });
    });
    const guidance = env.authenticatedContext('g', { role: 'guidance', email: 'g@gmail.com' }).firestore();
    const student = env.authenticatedContext('s', { role: 'student', email: 's@gmail.com' }).firestore();
    const draft = {
      title: 'Assessment', description: '', instructions: '', categoryId: '',
      questions: [{ prompt: 'Question', type: 'shortAnswer', required: true, choices: '' }],
      archived: false, createdBy: 'g@gmail.com', createdAt: serverTimestamp(), updatedAt: serverTimestamp(),
    };
    const ref = doc(guidance, 'assessmentDrafts', 'one');
    await assertFails(setDoc(doc(student, 'assessmentDrafts', 'one'), draft));
    await assertFails(setDoc(ref, { ...draft, title: ' ' }));
    await assertFails(setDoc(ref, { ...draft, createdBy: 'other' }));
    await assertFails(setDoc(ref, { ...draft, questions: Array(101).fill({}) }));
    await assertSucceeds(setDoc(ref, draft));
    await assertSucceeds(getDoc(ref));
    await assertFails(getDoc(doc(student, 'assessmentDrafts', 'one')));
    await assertFails(updateDoc(ref, { createdBy: 'other', updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { published: true, updatedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(ref, { title: 'Revised', updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { archived: true, updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { deleted: true, updatedAt: serverTimestamp() }));
    await assertFails(deleteDoc(ref));
    console.log('Assessment draft access and validation rules passed.');
  } finally {
    await env.cleanup();
  }
}
main().catch((error) => { console.error(error); process.exitCode = 1; });
