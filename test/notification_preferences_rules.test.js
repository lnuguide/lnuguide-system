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
      await setDoc(doc(context.firestore(), 'staff/g1@gmail.com'), {
        uid: 'g1', active: true, role: 'guidance_personnel',
      });
    });
    const as = (uid, role) => env.authenticatedContext(uid, { role }).firestore();
    const student = as('s1', 'student');
    const guidance = env.authenticatedContext('g1', {
      role: 'guidance', email: 'g1@gmail.com',
    }).firestore();
    const other = as('s2', 'student');
    const anonymous = env.unauthenticatedContext().firestore();
    const ref = (db, uid) => doc(db, 'notificationPreferences', uid);
    await assertSucceeds(setDoc(ref(student, 's1'), { all: false }));
    await assertSucceeds(setDoc(ref(student, 's1'), { message: false }, { merge: true }));
    await assertSucceeds(getDoc(ref(student, 's1')));
    await assertSucceeds(setDoc(ref(guidance, 'g1'), { emergency: false }));
    await assertSucceeds(setDoc(ref(guidance, 'g1'), { email: false }, { merge: true }));
    await assertSucceeds(setDoc(ref(student, 's1'), { email: false }, { merge: true }));
    await assertFails(getDoc(ref(other, 's1')));
    await assertFails(getDoc(ref(guidance, 's1')));
    await assertFails(getDoc(ref(anonymous, 's1')));
    await assertFails(setDoc(ref(other, 's1'), { all: true }, { merge: true }));
    await assertFails(setDoc(ref(student, 's1'), { all: 'yes' }, { merge: true }));
    await assertFails(setDoc(ref(student, 's1'), { email: 'yes' }, { merge: true }));
    await assertFails(setDoc(ref(student, 's1'), { critical: false }, { merge: true }));
    await assertFails(deleteDoc(ref(student, 's1')));
    const receipt = (db, uid) => doc(db, 'notificationReads', uid, 'items', 'message-id');
    await assertSucceeds(setDoc(receipt(student, 's1'), {
      notificationId: 'message:example', readAt: serverTimestamp(),
    }));
    await assertSucceeds(getDoc(receipt(student, 's1')));
    await assertFails(getDoc(receipt(other, 's1')));
    await assertFails(getDoc(receipt(guidance, 's1')));
    await assertFails(setDoc(receipt(other, 's1'), {
      notificationId: 'message:example', readAt: serverTimestamp(),
    }));
    await assertFails(setDoc(receipt(student, 's1'), {
      notificationId: '', readAt: serverTimestamp(),
    }));
    await assertFails(setDoc(receipt(student, 's1'), {
      notificationId: 'test', readAt: serverTimestamp(), extra: true,
    }));
    await assertFails(deleteDoc(receipt(student, 's1')));
    await env.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), 'staff/g1@gmail.com'), { active: false });
    });
    await assertFails(getDoc(ref(guidance, 'g1')));
    await assertFails(setDoc(ref(guidance, 'g1'), { email: true }, { merge: true }));
    console.log('Notification preference owner and validation rules passed.');
  } finally {
    await env.cleanup();
  }
}

main().catch((error) => { console.error(error); process.exitCode = 1; });
