'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { createGuidanceAccessHandler } = require('../web/api/_guidance_access_handler');
const { createRetiredInvitationsHandler } = require('../web/api/_retired_invitations_handler');
const { registerGuidance } = require('../scripts/register_guidance_core');

function fixture() {
  const docs = new Map();
  const account = { uid: 'g', email: 'g@gmail.com', emailVerified: true, disabled: false };
  const db = {
    collection: (name) => ({
      doc: (id) => ({
        key: `${name}/${id || 'audit-1'}`,
        async get() { return { exists: docs.has(this.key), data: () => docs.get(this.key) }; },
      }),
    }),
    async runTransaction(fn) {
      const writes = [];
      await fn({
        get: (ref) => ref.get(),
        create: (ref, data) => writes.push([ref.key, data]),
      });
      for (const [key, data] of writes) {
        assert.equal(docs.has(key), false);
        docs.set(key, data);
      }
    },
  };
  const auth = {
    getUser: async () => ({ ...account }),
    verifyIdToken: async (token, revoked) => {
      assert.equal(revoked, true);
      if (token === 'invalid') throw Object.assign(new Error('invalid'), { code: 'auth/invalid-id-token' });
      return { uid: token, email: `${token}@gmail.com`, role: token === 'student' ? 'student' : 'guidance' };
    },
  };
  const access = createGuidanceAccessHandler({ auth, db, log: () => {} });
  const retired = createRetiredInvitationsHandler({ guidanceAccess: access });
  async function call(handler, body, token = 'g') {
    const res = {
      setHeader() {}, status(code) { this.code = code; return this; },
      json(value) { this.body = value; return this; }, end() { return this; },
    };
    await handler({ method: 'POST', headers: token ? { authorization: `Bearer ${token}` } : {}, body }, res);
    return res;
  }
  return { docs, account, db, auth, access, retired, call,
    register: (options = {}) => registerGuidance({ auth, db, uid: 'g', email: 'g@gmail.com',
      timestamp: () => 'timestamp', ...options }) };
}

test('developer registration only authorizes verified existing accounts and records an audit event', async () => {
  const f = fixture();
  await f.register();
  assert.deepEqual(f.docs.get('staff/g@gmail.com'), {
    uid: 'g', active: true, role: 'guidance_personnel', createdAt: 'timestamp',
  });
  assert.equal(f.docs.get('administrativeAudit/audit-1').action, 'guidance_preregistered');
  await assert.rejects(f.register(), /already exists/);
});

test('registration rejects unverified, disabled, mismatched and student accounts without writes', async () => {
  for (const change of [
    (f) => { f.account.emailVerified = false; },
    (f) => { f.account.disabled = true; },
    (f) => { f.account.email = 'other@gmail.com'; },
    (f) => { f.docs.set('students/g', { status: 'verified' }); },
    (f) => { f.docs.set('users/g', { role: 'student', email: 'g@gmail.com' }); },
    (f) => { f.docs.set('staff/g@gmail.com', { uid: 'g', active: false }); },
  ]) {
    const f = fixture();
    change(f);
    const before = structuredClone([...f.docs]);
    await assert.rejects(f.register());
    assert.deepEqual([...f.docs], before);
  }
  await assert.rejects(fixture().register({ email: 'G@gmail.com' }));
});

test('capability requires an active matching staff account and verified token', async () => {
  const f = fixture();
  assert.equal((await f.call(f.access, {}, null)).code, 401);
  assert.equal((await f.call(f.access, {}, 'invalid')).code, 401);
  assert.equal((await f.call(f.access, {}, 'student')).code, 403);
  assert.equal((await f.call(f.access, {})).code, 403);
  await f.register();
  assert.deepEqual((await f.call(f.access, {})).body, { canManageStudentStatus: true });
  f.docs.get('staff/g@gmail.com').role = 'head_guidance_counselor';
  assert.equal((await f.call(f.access, {})).code, 200);
  f.docs.get('staff/g@gmail.com').active = false;
  assert.equal((await f.call(f.access, {})).code, 403);
  f.docs.get('staff/g@gmail.com').active = true;
  f.docs.get('staff/g@gmail.com').uid = 'other';
  assert.equal((await f.call(f.access, {})).code, 403);
});

test('invitation actions are retired and legacy capability never grants Head', async () => {
  const f = fixture();
  await f.register();
  for (const action of ['invite', 'resend', 'revoke', 'accept', 'list', 'history']) {
    assert.equal((await f.call(f.retired, { action }, null)).code, 410);
    assert.equal((await f.call(f.retired, { action })).code, 410);
  }
  assert.deepEqual((await f.call(f.retired, { action: 'capabilities' })).body, { isHead: false });
  f.docs.get('staff/g@gmail.com').active = false;
  assert.equal((await f.call(f.retired, { action: 'capabilities' })).code, 403);
});

test('public invitation route is wired to the retired handler', async () => {
  const f = fixture();
  await f.register();
  const libPath = require.resolve('../web/api/_lib');
  const routePath = require.resolve('../web/api/guidance-invitations');
  const previousLib = require.cache[libPath];
  const previousRoute = require.cache[routePath];
  try {
    require.cache[libPath] = {
      id: libPath, filename: libPath, loaded: true,
      exports: { admin: { auth: () => f.auth }, db: f.db },
    };
    delete require.cache[routePath];
    const route = require(routePath);
    for (const action of ['invite', 'resend', 'revoke', 'accept', 'list', 'history']) {
      assert.equal((await f.call(route, { action })).code, 410);
    }
    assert.deepEqual((await f.call(route, { action: 'capabilities' })).body, { isHead: false });
    assert.equal((await f.call(route, { action: 'capabilities' }, 'student')).code, 403);
  } finally {
    if (previousLib) require.cache[libPath] = previousLib;
    else delete require.cache[libPath];
    if (previousRoute) require.cache[routePath] = previousRoute;
    else delete require.cache[routePath];
  }
});
