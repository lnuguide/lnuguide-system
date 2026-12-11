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
    const student = env.authenticatedContext('s', { role: 'student' }).firestore();
    const ref = (db, id) => doc(db, 'teacherDirectory', id);
    const record = () => ({
      code: 'T01', name: 'Teacher', department: 'Sciences',
      subjects: { M01: 'Mathematics', M02: 'Statistics' }, deleted: false,
      createdAt: serverTimestamp(), updatedAt: serverTimestamp(),
    });
    await assertFails(setDoc(ref(student, 'T01'), record()));
    await assertSucceeds(setDoc(ref(guidance, 'T01'), record()));
    await assertFails(getDoc(ref(student, 'T01')));
    await assertSucceeds(getDoc(ref(guidance, 'T01')));
    await assertFails(setDoc(ref(guidance, 't01'), record()));
    await assertFails(updateDoc(ref(student, 'T01'), { name: 'Changed', updatedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(ref(guidance, 'T01'), { name: 'Updated', updatedAt: serverTimestamp() }));
    await assertFails(deleteDoc(ref(guidance, 'T01')));
    await assertSucceeds(updateDoc(ref(guidance, 'T01'), { deleted: true, updatedAt: serverTimestamp() }));
    await assertFails(setDoc(ref(guidance, 'T01'), record()));
    await assertFails(updateDoc(ref(guidance, 'T01'), { deleted: false, updatedAt: serverTimestamp() }));
    console.log('Teacher directory authorization and reserved-code rules passed.');
  } finally { await env.cleanup(); }
}
main().catch((error) => { console.error(error); process.exitCode = 1; });
