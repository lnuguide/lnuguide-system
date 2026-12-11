'use strict';

const fs = require('fs');
const { initializeTestEnvironment, assertFails, assertSucceeds } = require('@firebase/rules-unit-testing');
const { doc, getDoc, setDoc, updateDoc, deleteDoc, serverTimestamp } = require('firebase/firestore');

async function main() {
  const env = await initializeTestEnvironment({
    projectId: 'demo-lnu',
    firestore: { rules: fs.readFileSync(process.argv[2], 'utf8') },
  });
  try {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'staff/g@gmail.com'), { uid: 'g', active: true, role: 'guidance_personnel' });
    });
    const guidance = env.authenticatedContext('g', { role: 'guidance', email: 'g@gmail.com' }).firestore();
    const student = env.authenticatedContext('s', { role: 'student', email: 's@gmail.com' }).firestore();
    const anonymous = env.unauthenticatedContext().firestore();
    const teacher = {
      teacherName: 'Instructor', teacherCode: 'T01', subjectName: 'Subject', subjectCode: 'S01',
      collegeDepartment: 'College', program: 'Program', assignedYearLevel: 3, archived: false,
      createdBy: 'g@gmail.com', createdAt: serverTimestamp(), updatedAt: serverTimestamp(),
    };
    const category = {
      name: 'Category', archived: false, createdBy: 'g@gmail.com',
      createdAt: serverTimestamp(), updatedAt: serverTimestamp(),
    };
    const teacherRef = doc(guidance, 'teacherAssignments', 'one');
    const categoryRef = doc(guidance, 'assessmentCategories', 'one');
    await assertFails(setDoc(doc(student, 'teacherAssignments', 'one'), teacher));
    await assertFails(setDoc(doc(guidance, 'teacherAssignments', 'bad'), { ...teacher, assignedYearLevel: 6 }));
    await assertFails(setDoc(doc(guidance, 'teacherAssignments', 'bad'), { ...teacher, subjectName: ' ' }));
    await assertFails(setDoc(doc(guidance, 'teacherAssignments', 'bad'), { ...teacher, createdBy: 'other' }));
    await assertSucceeds(setDoc(teacherRef, teacher));
    await assertSucceeds(getDoc(teacherRef));
    await assertFails(getDoc(doc(student, 'teacherAssignments', 'one')));
    await assertFails(getDoc(doc(anonymous, 'teacherAssignments', 'one')));
    await assertFails(updateDoc(teacherRef, { createdBy: 'other', updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(teacherRef, { assignedYearLevel: 0, updatedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(teacherRef, { subjectName: 'New subject', updatedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(teacherRef, { archived: true, updatedAt: serverTimestamp() }));
    await assertFails(deleteDoc(teacherRef));
    await assertFails(setDoc(doc(student, 'assessmentCategories', 'one'), category));
    await assertFails(setDoc(doc(guidance, 'assessmentCategories', 'bad'), { ...category, name: ' ' }));
    await assertSucceeds(setDoc(categoryRef, category));
    await assertFails(getDoc(doc(student, 'assessmentCategories', 'one')));
    await assertFails(updateDoc(categoryRef, { createdBy: 'other', updatedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(categoryRef, { name: 'Revised', updatedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(categoryRef, { archived: true, updatedAt: serverTimestamp() }));
    await assertFails(deleteDoc(categoryRef));
    console.log('Teacher assignment and category rules passed.');
  } finally {
    await env.cleanup();
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
