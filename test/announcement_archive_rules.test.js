'use strict';

const fs = require('fs');
const { initializeTestEnvironment, assertFails, assertSucceeds } = require('@firebase/rules-unit-testing');
const { doc, getDoc, setDoc, updateDoc, serverTimestamp } = require('firebase/firestore');

async function main() {
  const env = await initializeTestEnvironment({
    projectId: 'demo-lnu', firestore: { rules: fs.readFileSync(process.argv[2], 'utf8') },
  });
  try {
    const guidance = env.authenticatedContext('g', { role: 'guidance', email: 'g@example.com' }).firestore();
    const student = env.authenticatedContext('s', { role: 'student' }).firestore();
    await env.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'students/s'), { status: 'verified' });
      await setDoc(doc(context.firestore(), 'staff/g@example.com'), { uid: 'g', active: true, role: 'guidance_personnel' });
    });
    const item = {
      title: 'Announcement', body: 'Content', audience: 'All students', category: 'General',
      linkUrl: '', isPublished: true, archived: false, createdBy: 'g@example.com',
      createdAt: serverTimestamp(), updatedAt: serverTimestamp(), publishedAt: serverTimestamp(),
    };
    const ref = doc(guidance, 'announcements/a');
    await assertSucceeds(setDoc(ref, item));
    await assertSucceeds(getDoc(doc(student, 'announcements/a')));
    await assertFails(updateDoc(doc(student, 'announcements/a'), { archived: true, isPublished: false }));
    await assertFails(updateDoc(ref, { archived: true, isPublished: true }));
    await assertSucceeds(updateDoc(ref, { archived: true, isPublished: false, updatedAt: serverTimestamp() }));
    await assertFails(getDoc(doc(student, 'announcements/a')));
    await assertSucceeds(getDoc(ref));
    await assertSucceeds(updateDoc(ref, { archived: false, isPublished: true, publishedAt: serverTimestamp(), updatedAt: serverTimestamp() }));
    await assertSucceeds(getDoc(doc(student, 'announcements/a')));
    await assertSucceeds(setDoc(doc(guidance, 'announcements/legacy'), {
      title: 'Legacy', body: 'Content', audience: 'All students', category: 'General',
      linkUrl: '', isPublished: true, createdBy: 'g@example.com',
      createdAt: serverTimestamp(), updatedAt: serverTimestamp(),
    }));
    console.log('Announcement archive and legacy access rules passed.');
  } finally {
    await env.cleanup();
  }
}

main().catch((error) => { console.error(error); process.exitCode = 1; });
