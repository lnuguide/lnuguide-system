'use strict';

const fs = require('fs');
const assert = require('node:assert/strict');
const { initializeTestEnvironment, assertFails, assertSucceeds } = require('@firebase/rules-unit-testing');
const { doc, collection, query, where, orderBy, documentId, getDoc, getDocs, setDoc, updateDoc, deleteDoc, serverTimestamp, Timestamp } = require('firebase/firestore');

async function main() {
  const env = await initializeTestEnvironment({
    projectId: 'demo-lnu', firestore: { rules: fs.readFileSync(process.argv[2], 'utf8') },
  });
  try {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, 'students', 's1'), { status: 'verified', fullName: 'Student One', studentId: 'S1' });
      await setDoc(doc(db, 'students', 's2'), { status: 'verified', fullName: 'Student Two' });
      await setDoc(doc(db, 'students', 'pending'), { status: 'pending', fullName: 'Pending' });
      await setDoc(doc(db, 'users', 'g1'), { role: 'guidance', email: 'g1@example.com' });
      await setDoc(doc(db, 'users', 'g2'), { role: 'guidance', email: 'g2@example.com' });
      for (const uid of ['g1', 'g2']) {
        await setDoc(doc(db, 'staff', `${uid}@example.com`), { uid, active: true, role: 'guidance_personnel' });
      }
    });
    const as = (uid, role) => env.authenticatedContext(uid, { role, email: `${uid}@example.com` }).firestore();
    const student = as('s1', 'student');
    const otherStudent = as('s2', 'student');
    const pending = as('pending', 'student');
    const guidance = as('g1', 'guidance');
    const otherGuidance = as('g2', 'guidance');
    const anonymous = env.unauthenticatedContext().firestore();
    const conversation = {
      studentUid: 's1', guidanceUid: 'g1', studentName: 'Student One', studentId: 'S1',
      guidanceEmail: 'g1@example.com', createdAt: serverTimestamp(),
    };
    const ref = (db) => doc(db, 'directConversations', 's1__g1');
    await assertFails(setDoc(ref(otherStudent), conversation));
    await assertFails(setDoc(ref(guidance), conversation));
    await assertFails(setDoc(doc(pending, 'directConversations', 'pending__g1'), {
      ...conversation, studentUid: 'pending', studentName: 'Pending',
    }));
    await assertFails(setDoc(ref(student), { ...conversation, guidanceUid: 'g2' }));
    await assertFails(setDoc(ref(student), { ...conversation, guidanceEmail: 'fake@example.com' }));
    await assertFails(setDoc(ref(student), { ...conversation, studentName: 'Fake name' }));
    await assertFails(setDoc(ref(student), { ...conversation, studentId: 'Fake ID' }));
    await assertFails(setDoc(doc(student, 'directConversations', 'different'), conversation));
    await env.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), 'staff/g1@example.com'), { active: false });
    });
    await assertFails(setDoc(ref(student), conversation));
    await env.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), 'staff/g1@example.com'), { active: true });
    });
    await assertSucceeds(setDoc(ref(student), conversation));
    await assertSucceeds(getDoc(ref(student)));
    await assertSucceeds(getDoc(ref(guidance)));
    await assertFails(getDoc(ref(otherStudent)));
    await assertFails(getDoc(ref(otherGuidance)));
    await assertFails(getDoc(ref(anonymous)));
    await assertSucceeds(getDocs(query(collection(student, 'directConversations'), where('studentUid', '==', 's1'))));
    await assertSucceeds(getDocs(query(collection(guidance, 'directConversations'), where('guidanceUid', '==', 'g1'))));
    await assertFails(getDocs(collection(student, 'directConversations')));
    await assertFails(updateDoc(ref(student), { guidanceUid: 'g2' }));
    await assertFails(deleteDoc(ref(guidance)));
    const message = (db, id) => doc(db, 'directConversations', 's1__g1', 'messages', id);
    await assertSucceeds(setDoc(message(student, 'one'), { senderUid: 's1', text: 'Hello', createdAt: serverTimestamp() }));
    await assertSucceeds(setDoc(message(guidance, 'two'), { senderUid: 'g1', text: 'Reply', createdAt: serverTimestamp() }));
    await assertSucceeds(setDoc(message(student, 'multiline'), { senderUid: 's1', text: 'First line\nSecond line', createdAt: serverTimestamp() }));
    await assertSucceeds(getDoc(message(student, 'two')));
    await assertSucceeds(getDoc(message(guidance, 'one')));
    await assertFails(getDoc(message(otherGuidance, 'one')));
    await assertFails(getDoc(message(otherStudent, 'one')));
    await assertFails(setDoc(message(otherGuidance, 'bad'), { senderUid: 'g2', text: 'No', createdAt: serverTimestamp() }));
    await assertFails(setDoc(message(student, 'bad'), { senderUid: 'g1', text: 'Spoof', createdAt: serverTimestamp() }));
    await assertFails(setDoc(message(student, 'bad'), { senderUid: 's1', text: '   ', createdAt: serverTimestamp() }));
    await assertFails(setDoc(message(student, 'bad'), { senderUid: 's1', text: 'a'.repeat(4001), createdAt: serverTimestamp() }));
    await assertFails(updateDoc(message(student, 'one'), { text: 'Edited' }));
    await assertFails(deleteDoc(message(guidance, 'two')));
    const inbox = (db, uid) => doc(db, 'directConversations', 's1__g1', 'inbox', uid);
    await assertSucceeds(setDoc(inbox(student, 's1'), { archived: true, hiddenAt: null }));
    await assertSucceeds(setDoc(inbox(guidance, 'g1'), { archived: false, hiddenAt: serverTimestamp() }));
    await assertSucceeds(getDoc(inbox(student, 's1')));
    await assertFails(getDoc(inbox(student, 'g1')));
    await assertFails(getDoc(inbox(otherGuidance, 's1')));
    await assertFails(setDoc(inbox(student, 'g1'), { archived: false, hiddenAt: null }));
    await assertFails(updateDoc(inbox(student, 's1'), { hiddenAt: Timestamp.fromMillis(0) }));
    await assertFails(deleteDoc(inbox(student, 's1')));
    await assertSucceeds(updateDoc(inbox(student, 's1'), { archived: false }));
    assert.equal((await getDoc(inbox(guidance, 'g1'))).data().archived, false);
    const receipts = (db, uid) => doc(db, 'directConversations', 's1__g1', 'receipts', uid);
    const received = await getDoc(message(student, 'two'));
    await assertFails(setDoc(receipts(student, 'g1'), { messageId: 'two', readAt: received.data().createdAt }));
    await assertFails(setDoc(receipts(otherGuidance, 'g2'), { messageId: 'two', readAt: received.data().createdAt }));
    await assertFails(setDoc(receipts(student, 's1'), { messageId: 'missing', readAt: received.data().createdAt }));
    await assertFails(setDoc(receipts(student, 's1'), { messageId: 'two', readAt: Timestamp.fromMillis(0) }));
    await assertSucceeds(setDoc(receipts(student, 's1'), { messageId: 'two', readAt: received.data().createdAt }));
    await assertSucceeds(getDoc(receipts(guidance, 's1')));
    await assertFails(getDoc(receipts(otherGuidance, 's1')));
    const earlier = await getDoc(message(student, 'one'));
    await assertFails(setDoc(receipts(student, 's1'), { messageId: 'one', readAt: earlier.data().createdAt }));
    await assertFails(deleteDoc(receipts(student, 's1')));
    const tieTime = Timestamp.fromMillis(Date.now() + 10000);
    await env.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(message(db, 'tie-a'), { senderUid: 'g1', text: 'a', createdAt: tieTime });
      await setDoc(message(db, 'tie-b'), { senderUid: 'g1', text: 'b', createdAt: tieTime });
    });
    await assertSucceeds(setDoc(receipts(student, 's1'), { messageId: 'tie-a', readAt: tieTime }));
    await assertSucceeds(setDoc(receipts(student, 's1'), { messageId: 'tie-b', readAt: tieTime }));
    await assertFails(setDoc(receipts(student, 's1'), { messageId: 'tie-a', readAt: tieTime }));
    const ordered = await assertSucceeds(getDocs(query(
      collection(student, 'directConversations', 's1__g1', 'messages'),
      orderBy('createdAt', 'desc'), orderBy(documentId(), 'desc'),
    )));
    assert.deepEqual(ordered.docs.slice(0, 2).map((snapshot) => snapshot.id), ['tie-b', 'tie-a']);
    await assertSucceeds(getDoc(message(guidance, 'one')));
    console.log('Direct messaging participant and message rules passed.');
  } finally {
    await env.cleanup();
  }
}

main().catch((error) => { console.error(error); process.exitCode = 1; });
