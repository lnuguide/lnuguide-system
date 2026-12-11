'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { createStudentRestrictionHandler } = require('../web/api/_student_restriction_handler');

function fixture() {
  const docs = new Map([
    ['guidanceGovernance/head', { uid: 'head', email: 'head@gmail.com' }],
    ['staff/head@gmail.com', { uid: 'head', active: true, role: 'head_guidance_counselor' }],
    ['staff/regular@gmail.com', { uid: 'regular', active: true, role: 'guidance_personnel' }],
    ['students/student', { status: 'verified', fullName: 'Sample', enrollmentData: 'preserved' }],
  ]);
  let auditId = 0;
  let revokeError;
  let onHistoryQuery;
  let beforeTransaction;
  const revoked = [];
  const ref = (name, id) => ({
    key: `${name}/${id}`,
    async get() { return snapshot(this.key); },
    async update(value) { docs.set(this.key, { ...docs.get(this.key), ...value }); },
  });
  const snapshot = (key) => ({ exists: docs.has(key), data: () => docs.get(key) });
  const auditQuery = (filters = []) => ({
    where: (field, op, value) => {
      assert.equal(op, '==');
      return auditQuery([...filters, [field, value]]);
    },
    orderBy: (field, direction) => {
      assert.equal(field, 'createdAt');
      assert.equal(direction, 'desc');
      return { limit: (size) => ({
        async get() {
          if (onHistoryQuery) onHistoryQuery();
          const events = [...docs.entries()]
            .filter(([key, data]) => key.startsWith('administrativeAudit/') &&
              filters.every(([name, value]) => data[name] === value))
            .sort((a, b) => b[1].createdAt.toMillis() - a[1].createdAt.toMillis())
            .slice(0, size);
          return { docs: events.map(([, data]) => ({ data: () => data })) };
        },
      }) };
    },
  });
  const db = {
    collection: (name) => ({
      doc: (id) => ref(name, id || `audit-${++auditId}`),
      ...(name === 'administrativeAudit' ? auditQuery() : {}),
    }),
    async runTransaction(fn) {
      if (beforeTransaction) beforeTransaction();
      const operations = [];
      const result = await fn({
        get: async (target) => snapshot(target.key),
        update: (target, value) => operations.push(() => docs.set(target.key, { ...docs.get(target.key), ...value })),
        set: (target, value) => operations.push(() => docs.set(target.key, value)),
      });
      operations.forEach((op) => op());
      return result;
    },
  };
  const handler = createStudentRestrictionHandler({
    db, timestamp: () => ({ toMillis: () => 123 }), log: () => {},
    auth: {
      async verifyIdToken(token, checkRevoked) {
        assert.equal(checkRevoked, true);
        if (token === 'head') return { uid: 'head', email: 'head@gmail.com', role: 'guidance' };
        if (token === 'regular') return { uid: 'regular', email: 'regular@gmail.com', role: 'guidance' };
        throw Object.assign(new Error('invalid'), { code: 'auth/invalid-id-token' });
      },
      async revokeRefreshTokens(uid) {
        if (revokeError) throw revokeError;
        revoked.push(uid);
      },
    },
  });
  async function call(body, token = 'head') {
    const res = {
      setHeader() {}, status(code) { this.code = code; return this; },
      json(body) { this.body = body; return this; }, end() { return this; },
    };
    await handler({ method: 'POST', headers: token ? { authorization: `Bearer ${token}` } : {}, body }, res);
    return res;
  }
  return {
    call, docs, revoked,
    failRevocation: (error) => { revokeError = error; },
    onHistoryQuery: (callback) => { onHistoryQuery = callback; },
    beforeTransaction: (callback) => { beforeTransaction = callback; },
  };
}
const request = {
  studentUid: 'student', status: 'graduated', reason: 'Official record verified',
  recordsVerified: true,
  verificationReference: 'REG-2026-001',
};

test('only active Guidance can restrict, with a reason and verification', async () => {
  const f = fixture();
  assert.equal((await f.call(request, null)).code, 401);
  assert.equal((await f.call(request, 'bad')).code, 401);
  f.docs.get('staff/regular@gmail.com').active = false;
  assert.equal((await f.call(request, 'regular')).code, 403);
  assert.equal((await f.call({ ...request, recordsVerified: false })).code, 400);
  assert.equal((await f.call({ ...request, verificationReference: '' })).code, 400);
  assert.equal((await f.call({ ...request, verificationReference: undefined })).code, 400);
  assert.equal((await f.call({ ...request, status: 'active' })).code, 400);
  assert.equal((await f.call({ ...request, reason: 'short' })).code, 400);
  f.docs.get('staff/head@gmail.com').active = false;
  assert.equal((await f.call(request)).code, 403);
  assert.equal(f.docs.get('students/student').accountStatus, undefined);
  assert.deepEqual(f.revoked, []);
});

test('restriction preserves enrollment data, audits and revokes sessions', async () => {
  for (const status of ['inactive', 'graduated', 'transferred']) {
    const f = fixture();
    assert.equal((await f.call({ ...request, status })).code, 200);
    assert.deepEqual(f.docs.get('students/student'), {
      status: 'verified', fullName: 'Sample', enrollmentData: 'preserved', accountStatus: status,
    });
    const audit = f.docs.get('administrativeAudit/audit-1');
    assert.equal(audit.previousStatus, 'active');
    assert.equal(audit.newStatus, status);
    assert.equal(audit.actorUid, 'head');
    assert.equal(audit.reason, request.reason);
    assert.equal(audit.verificationReference, request.verificationReference);
    assert.equal(audit.revocationStatus, 'completed');
    assert.deepEqual(f.revoked, ['student']);
  }
});

test('revocation failure is explicit and retry repeats revocation without restoring access', async () => {
  const f = fixture();
  f.failRevocation(new Error('unavailable'));
  const result = await f.call(request);
  assert.equal(result.code, 503);
  assert.equal(result.body.restrictionApplied, true);
  assert.equal(f.docs.get('students/student').accountStatus, 'graduated');
  assert.equal(f.docs.get('administrativeAudit/audit-1').revocationStatus, 'pending');
  f.failRevocation(null);
  assert.equal((await f.call(request)).code, 200);
  assert.equal(f.docs.get('administrativeAudit/audit-2').previousStatus, 'graduated');
  assert.deepEqual(f.revoked, ['student']);
});

test('missing students and unknown account statuses are rejected', async () => {
  const f = fixture();
  assert.equal((await f.call({ ...request, studentUid: 'missing' })).code, 404);
  f.docs.get('students/student').accountStatus = 'unknown';
  assert.equal((await f.call(request)).code, 409);
  assert.deepEqual(f.revoked, []);
});

test('history is Guidance-only, limited, ordered, and scoped to one student', async () => {
  const f = fixture();
  for (let i = 0; i < 55; i++) {
    f.docs.set(`administrativeAudit/event-${i}`, {
      action: 'student_restriction', studentUid: 'student',
      actorUid: 'head', actorEmail: 'head@gmail.com',
      previousStatus: 'active', newStatus: 'inactive', reason: `reason-${i}`,
      verificationReference: 'REG-123', createdAt: { toMillis: () => i },
      revocationStatus: 'completed',
    });
  }
  f.docs.set('administrativeAudit/other', {
    action: 'student_restriction', studentUid: 'other', createdAt: { toMillis: () => 999 },
  });
  const request = { action: 'history', studentUid: 'student' };
  assert.equal((await f.call(request, 'regular')).code, 200);
  assert.equal((await f.call(request, 'bad')).code, 401);
  assert.equal((await f.call({ ...request, studentUid: 'bad/path' })).code, 400);
  const result = await f.call(request);
  assert.equal(result.code, 200);
  assert.equal(result.body.events.length, 50);
  assert.equal(result.body.events[0].reason, 'reason-54');
  assert.equal(result.body.events[49].createdAt, 5);
  assert.equal(result.body.events[0].verificationReference, 'REG-123');
  f.docs.get('staff/head@gmail.com').active = false;
  assert.equal((await f.call(request)).code, 403);
});

test('history is not returned if Head authority changes during the query', async () => {
  const f = fixture();
  f.onHistoryQuery(() => { f.docs.get('staff/head@gmail.com').active = false; });
  const response = await f.call({ action: 'history', studentUid: 'student' });
  assert.equal(response.code, 403);
  assert.equal(response.body.events, undefined);
});

test('regular Guidance can restrict while inactive or mismatched staff cannot', async () => {
  const f = fixture();
  assert.equal((await f.call(request, 'regular')).code, 200);
  assert.equal(f.docs.get('administrativeAudit/audit-1').actorUid, 'regular');
  f.docs.get('staff/regular@gmail.com').uid = 'different';
  assert.equal((await f.call(request, 'regular')).code, 403);
});

test('student restriction rechecks active staff inside the write transaction', async () => {
  const f = fixture();
  f.beforeTransaction(() => { f.docs.get('staff/regular@gmail.com').active = false; });
  assert.equal((await f.call(request, 'regular')).code, 403);
  assert.equal(f.docs.get('students/student').accountStatus, undefined);
  assert.deepEqual(f.revoked, []);
});
