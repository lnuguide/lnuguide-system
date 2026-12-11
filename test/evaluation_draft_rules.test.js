const fs = require('fs');
const {
  initializeTestEnvironment, assertSucceeds, assertFails,
} = require('@firebase/rules-unit-testing');
const {
  doc, getDoc, setDoc, updateDoc, deleteDoc, serverTimestamp,
} = require('firebase/firestore');

async function main() {
  const env = await initializeTestEnvironment({
    projectId: 'demo-lnu',
    firestore: { rules: fs.readFileSync(process.argv[2], 'utf8') },
  });
  try {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'staff', 'guidance@gmail.com'), {
        uid: 'guidance', role: 'guidance_personnel', active: true,
      });
    });
    const guidance = env.authenticatedContext('guidance', {
      role: 'guidance', email: 'guidance@gmail.com',
    }).firestore();
    const student = env.authenticatedContext('student', {
      role: 'student', email: 'student@gmail.com',
    }).firestore();
    const anonymous = env.unauthenticatedContext().firestore();
    const draft = {
      title: 'Evaluation', instructor: 'Teacher', subject: 'Subject',
      questions: 'Question one\nQuestion two', archived: false,
      createdBy: 'guidance@gmail.com',
      createdAt: serverTimestamp(), updatedAt: serverTimestamp(),
    };
    const ref = doc(guidance, 'evaluationDrafts', 'one');
    await assertFails(setDoc(doc(student, 'evaluationDrafts', 'one'), draft));
    await assertFails(setDoc(ref, { ...draft, createdBy: 'other@gmail.com' }));
    await assertFails(setDoc(ref, { ...draft, published: true }));
    await assertSucceeds(setDoc(ref, draft));
    await assertSucceeds(getDoc(ref));
    await assertFails(getDoc(doc(student, 'evaluationDrafts', 'one')));
    await assertFails(getDoc(doc(anonymous, 'evaluationDrafts', 'one')));
    await assertFails(updateDoc(doc(student, 'evaluationDrafts', 'one'), {
      title: 'Tampered', updatedAt: serverTimestamp(),
    }));
    await assertFails(updateDoc(ref, {
      createdBy: 'other@gmail.com', updatedAt: serverTimestamp(),
    }));
    await assertFails(updateDoc(ref, {
      published: true, updatedAt: serverTimestamp(),
    }));
    await assertSucceeds(updateDoc(ref, {
      title: 'Revised', updatedAt: serverTimestamp(),
    }));
    await assertSucceeds(updateDoc(ref, {
      teacherCode: 'T-1', subjectCode: 'S-1', department: 'Education',
      assignedDepartment: 'Sciences',
      eligibleYears: [1, 3],
      structuredQuestions: [
        { prompt: 'Question', type: 'multipleChoice', required: true, choices: 'Yes\nNo' },
      ],
      updatedAt: serverTimestamp(),
    }));
    await assertFails(updateDoc(ref, {
      assignedDepartment: 123, updatedAt: serverTimestamp(),
    }));
    await assertFails(updateDoc(ref, {
      eligibleYears: [6], updatedAt: serverTimestamp(),
    }));
    await assertFails(updateDoc(ref, {
      structuredQuestions: Array(101).fill({}), updatedAt: serverTimestamp(),
    }));
    await assertFails(updateDoc(doc(student, 'evaluationDrafts', 'one'), {
      structuredQuestions: [], updatedAt: serverTimestamp(),
    }));
    await assertFails(updateDoc(ref, {
      archived: true, updatedAt: serverTimestamp(),
    }));
    await assertFails(updateDoc(ref, { deleted: true, updatedAt: serverTimestamp() }));
    await assertFails(deleteDoc(doc(student, 'evaluationDrafts', 'one')));
    await assertFails(deleteDoc(ref));
    console.log('Evaluation draft access and validation rules passed.');
  } finally {
    await env.cleanup();
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
