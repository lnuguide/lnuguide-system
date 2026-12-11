'use strict';

const fs = require('node:fs');
const assert = require('node:assert/strict');
const { initializeTestEnvironment, assertFails, assertSucceeds } = require('@firebase/rules-unit-testing');
const { doc, collection, getDoc, setDoc, updateDoc, getDocs, runTransaction, serverTimestamp,
  query, where, orderBy, limit } = require('firebase/firestore');
const { createStudentRestrictionHandler } = require('../web/api/_student_restriction_handler');

async function main() {
  const env = await initializeTestEnvironment({
    projectId: 'demo-lnu', firestore: { rules: fs.readFileSync('firestore.rules', 'utf8') },
  });
  try {
    await env.clearFirestore();
    const oldSession = env.authenticatedContext('student', { role: 'student' }).firestore();
    const guidance = env.authenticatedContext('regular', {
      role: 'guidance', email: 'regular@gmail.com',
    }).firestore();
    await env.withSecurityRulesDisabled(async (context) => {
      const firestore = context.firestore();
      await setDoc(doc(firestore, 'guidanceGovernance/head'), { uid: 'head', email: 'head@gmail.com' });
      await setDoc(doc(firestore, 'staff/head@gmail.com'), {
        uid: 'head', role: 'head_guidance_counselor', active: true,
      });
      await setDoc(doc(firestore, 'staff/regular@gmail.com'), {
        uid: 'regular', role: 'guidance_personnel', active: true,
      });
      await setDoc(doc(firestore, 'students/student'), {
        status: 'verified', fullName: 'Sample Student', studentId: 'S1', yearLevel: 1,
      });
      await setDoc(doc(firestore, 'notificationPreferences/student'), { email: true });
      await setDoc(doc(firestore, 'guidanceInvitations/historical'), { status: 'accepted' });
      const ref = (target) => ({
        target,
        get: async () => {
          const snap = await getDoc(target);
          return { exists: snap.exists(), data: () => snap.data() };
        },
        update: (data) => updateDoc(target, data),
      });
      const db = {
        collection: (name) => ({
          doc: (id) => ref(id ? doc(firestore, name, id) : doc(collection(firestore, name))),
          where: (field, op, value) => ({
            where: (field2, op2, value2) => ({
              orderBy: (orderField, direction) => ({
                limit: (size) => ({
                  async get() {
                    return getDocs(query(collection(firestore, name), where(field, op, value),
                      where(field2, op2, value2), orderBy(orderField, direction), limit(size)));
                  },
                }),
              }),
            }),
          }),
        }),
        runTransaction: (callback) => runTransaction(firestore, (tx) => callback({
          get: async (target) => {
            const snap = await tx.get(target.target);
            return { exists: snap.exists(), data: () => snap.data() };
          },
          update: (target, value) => tx.update(target.target, value),
          set: (target, value) => tx.set(target.target, value),
        })),
      };
      const revoked = [];
      const handler = createStudentRestrictionHandler({
        db, timestamp: serverTimestamp,
        auth: {
          verifyIdToken: async (token) => ({ uid: token, email: `${token}@gmail.com`, role: 'guidance' }),
          revokeRefreshTokens: async (uid) => revoked.push(uid),
        },
      });
      async function call(token, body = {
        studentUid: 'student', status: 'transferred', reason: 'Official record verified',
        recordsVerified: true, verificationReference: 'REG-2026-001',
      }) {
        const res = {
          setHeader() {}, status(code) { this.code = code; return this; },
          json(body) { this.body = body; return this; }, end() { return this; },
        };
        await handler({
          method: 'POST', headers: { authorization: `Bearer ${token}` },
          body,
        }, res);
        return res;
      }
      await assertSucceeds(getDoc(doc(oldSession, 'notificationPreferences/student')));
      await assertFails(getDoc(doc(guidance, 'guidanceGovernance/head')));
      await assertFails(setDoc(doc(guidance, 'guidanceGovernance/head'), { uid: 'regular' }));
      await assertFails(getDoc(doc(guidance, 'administrativeAudit/nope')));
      await assertFails(setDoc(doc(guidance, 'administrativeAudit/fake'), { actorUid: 'regular' }));
      await assertFails(getDocs(collection(guidance, 'administrativeAudit')));
      await assertFails(getDoc(doc(guidance, 'guidanceInvitations/historical')));
      await assertFails(setDoc(doc(guidance, 'guidanceInvitations/historical'), { status: 'pending' }));
      await assertFails(setDoc(doc(guidance, 'staff/regular@gmail.com'), { uid: 'regular', active: true, role: 'guidance_personnel' }));
      await assertFails(getDoc(doc(oldSession, 'guidanceInvitations/historical')));
      await assertFails(setDoc(doc(oldSession, 'guidanceInvitations/historical'), { status: 'pending' }));
      await assertFails(getDoc(doc(guidance, 'headTransfers/fake')));
      await assertFails(setDoc(doc(guidance, 'headTransfers/fake'), { status: 'completed' }));
      assert.equal((await call('unknown')).code, 403);
      assert.equal((await call('regular')).code, 200);
      await assertFails(getDoc(doc(oldSession, 'notificationPreferences/student')));
      await assertSucceeds(getDoc(doc(oldSession, 'students/student')));
      const student = (await getDoc(doc(firestore, 'students/student'))).data();
      assert.equal(student.status, 'verified');
      assert.equal(student.accountStatus, 'transferred');
      const audit = await getDocs(collection(firestore, 'administrativeAudit'));
      assert.equal(audit.size, 1);
      assert.equal(audit.docs[0].data().revocationStatus, 'completed');
      assert.equal(audit.docs[0].data().verificationReference, 'REG-2026-001');
      assert.deepEqual(revoked, ['student']);
      const historyRequest = { action: 'history', studentUid: 'student' };
      assert.equal((await call('unknown', historyRequest)).code, 403);
      assert.equal((await call('regular', historyRequest)).code, 200);
      const history = await call('head', historyRequest);
      assert.equal(history.code, 200);
      assert.equal(history.body.events.length, 1);
      assert.equal(history.body.events[0].actorUid, 'regular');
      assert.equal(history.body.events[0].previousStatus, 'active');
      assert.equal(history.body.events[0].newStatus, 'transferred');
      assert.equal(history.body.events[0].verificationReference, 'REG-2026-001');
      assert.equal(history.body.events[0].revocationStatus, 'completed');
      assert.equal(typeof history.body.events[0].createdAt, 'number');
      assert.deepEqual((await call('head', { action: 'history', studentUid: 'other' })).body.events, []);
    });
  } finally {
    await env.cleanup();
  }
}

main().catch((error) => { console.error(error); process.exitCode = 1; });
