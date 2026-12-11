'use strict';

const fs = require('fs');
const { initializeTestEnvironment, assertFails, assertSucceeds } = require('@firebase/rules-unit-testing');
const { doc, getDoc, setDoc, updateDoc, serverTimestamp, writeBatch } = require('firebase/firestore');

async function main() {
  const env = await initializeTestEnvironment({
    projectId: 'demo-lnu',
    firestore: { rules: fs.readFileSync('firestore.rules', 'utf8') },
  });
  try {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      for (const uid of ['legacy', 'active', 'inactive', 'graduated', 'transferred', 'invalid']) {
        const accountStatus = uid === 'legacy' ? {} : { accountStatus: uid };
        await setDoc(doc(db, 'students', uid), {
          status: 'verified', fullName: 'Sample Student', studentId: 'S1',
          email: `${uid}@example.com`, contactNumber: '1234567', college: 'College',
          program: 'Program', yearLevel: 1, ...accountStatus,
        });
        await setDoc(doc(db, 'notificationPreferences', uid), { email: true });
        await setDoc(doc(db, 'studentLoads', uid), { fileName: 'load.pdf' });
        await setDoc(doc(db, 'emergencyReports', uid), { studentUid: uid });
      }
    });
    for (const uid of ['legacy', 'active', 'inactive', 'graduated', 'transferred', 'invalid']) {
      const db = env.authenticatedContext(uid, { role: 'student' }).firestore();
      const allowed = uid === 'legacy' || uid === 'active';
      await assertSucceeds(getDoc(doc(db, 'students', uid)));
      const check = allowed ? assertSucceeds : assertFails;
      await check(getDoc(doc(db, 'notificationPreferences', uid)));
      await check(setDoc(doc(db, 'notificationReads', uid, 'items', 'n1'), {
        notificationId: 'n1', readAt: serverTimestamp(),
      }));
      await check(getDoc(doc(db, 'studentLoads', uid)));
      await check(getDoc(doc(db, 'emergencyReports', uid)));
      await assertFails(updateDoc(doc(db, 'students', uid), { accountStatus: 'active' }));
    }
    async function createProfile(uid, statusField) {
      const email = `${uid}@example.com`;
      const db = env.authenticatedContext(uid, { role: 'student', email }).firestore();
      const batch = writeBatch(db);
      batch.set(doc(db, 'studentIds', uid), { uid });
      batch.set(doc(db, 'students', uid), {
        studentId: uid, fullName: 'Sample Student', email,
        contactNumber: '1234567', college: 'College', program: 'Program', yearLevel: 1,
        status: 'notSubmitted', ...statusField,
      });
      return batch.commit();
    }
    await assertSucceeds(createProfile('NEW-1', {}));
    await assertFails(createProfile('NEW-2', { accountStatus: 'active' }));
    const newStudent = env.authenticatedContext('NEW-1', {
      role: 'student', email: 'NEW-1@example.com',
    }).firestore();
    await assertSucceeds(updateDoc(doc(newStudent, 'students', 'NEW-1'), {
      fullName: 'Updated Student',
    }));
    await assertFails(updateDoc(doc(newStudent, 'students', 'NEW-1'), {
      fullName: 'Updated Again', accountStatus: 'active',
    }));
  } finally {
    await env.cleanup();
  }
}

main().catch((error) => { console.error(error); process.exitCode = 1; });
