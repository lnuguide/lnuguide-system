'use strict';

const fs = require('node:fs');
const { initializeTestEnvironment, assertFails, assertSucceeds } = require('@firebase/rules-unit-testing');
const { doc, getDoc, getDocs, collection, setDoc, updateDoc, serverTimestamp } = require('firebase/firestore');

async function main() {
  const env = await initializeTestEnvironment({
    projectId: 'demo-lnu', firestore: { rules: fs.readFileSync('firestore.rules', 'utf8') },
  });
  try {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, 'staff/g@gmail.com'), { uid: 'g', active: true, role: 'guidance_personnel' });
      await setDoc(doc(db, 'students/s'), { status: 'verified', fullName: 'Sample' });
      await setDoc(doc(db, 'notificationPreferences/g'), { email: true });
      await setDoc(doc(db, 'evaluationDrafts/d'), { title: 'Draft' });
      await setDoc(doc(db, 'directConversations/s__g'), { studentUid: 's', guidanceUid: 'g' });
      await setDoc(doc(db, 'directConversations/s__g/messages/m'), { senderUid: 's', text: 'Private' });
    });
    const active = env.authenticatedContext('g', { role: 'guidance', email: 'g@gmail.com' }).firestore();
    const spoof = env.authenticatedContext('other', { role: 'guidance', email: 'g@gmail.com' }).firestore();
    const missingEmail = env.authenticatedContext('g', { role: 'guidance' }).firestore();
    const wrongRole = env.authenticatedContext('g', { role: 'student', email: 'g@gmail.com' }).firestore();
    const student = env.authenticatedContext('s', { role: 'student', email: 's@gmail.com' }).firestore();
    const unauthenticated = env.unauthenticatedContext().firestore();
    await assertFails(getDoc(doc(spoof, 'students/s')));
    await assertFails(getDoc(doc(missingEmail, 'students/s')));
    await assertFails(getDoc(doc(wrongRole, 'students/s')));
    await assertFails(updateDoc(doc(active, 'staff/g@gmail.com'), { active: true }));
    for (const client of [student, active, unauthenticated]) {
      await assertFails(setDoc(doc(client, 'staff/s@gmail.com'), {
        uid: 's', active: true, role: 'guidance_personnel',
      }));
      await assertFails(setDoc(doc(client, 'users/s'), {
        email: 's@gmail.com', role: 'guidance',
      }));
    }
    await assertSucceeds(getDoc(doc(active, 'students/s')));
    await assertSucceeds(getDocs(collection(active, 'students')));
    await assertSucceeds(getDoc(doc(active, 'directConversations/s__g/messages/m')));
    await assertSucceeds(getDoc(doc(active, 'notificationPreferences/g')));
    await env.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), 'staff/g@gmail.com'), { active: false });
    });
    await assertFails(getDoc(doc(active, 'students/s')));
    await assertFails(getDocs(collection(active, 'students')));
    await assertFails(getDoc(doc(active, 'evaluationDrafts/d')));
    await assertFails(getDoc(doc(active, 'notificationPreferences/g')));
    await assertFails(getDoc(doc(active, 'directConversations/s__g/messages/m')));
    await assertFails(setDoc(doc(active, 'directConversations/s__g/messages/new'), {
      senderUid: 'g', text: 'Denied', createdAt: serverTimestamp(),
    }));
    await env.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), 'staff/g@gmail.com'), { active: true, role: 'unknown' });
    });
    await assertFails(getDoc(doc(active, 'students/s')));
    console.log('Guidance active-state and stale-claim Firestore checks passed.');
  } finally {
    await env.cleanup();
  }
}

main().catch((error) => { console.error(error); process.exitCode = 1; });
