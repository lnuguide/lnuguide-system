'use strict';

const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const vm = require('node:vm');

function fixture({ role = 'student', active = true, expired = false, missing = false } = {}) {
  const hash = value => crypto.createHash('sha256').update(value).digest('hex');
  const challenge = {
    salt: 'salt',
    hash: hash('salt123456'),
    expiresAt: Date.now() + (expired ? -1000 : 60000),
    attempts: 0,
  };
  const writes = [];
  let tokenCount = 0;
  const db = {
    collection(name) {
      return {
        doc(id) {
          return {
            name, id,
            async get() { return { exists: false }; },
            async set(value) { writes.push({ name, value }); },
          };
        },
      };
    },
    async runTransaction(fn) {
      return fn({
        async get() { return { exists: true, data: () => challenge }; },
        delete() {},
        update(ref, value) { Object.assign(challenge, value); },
      });
    },
  };
  const auth = {
    async getUserByEmail(email) {
      if (missing) throw Object.assign(new Error('not found'), { code: 'auth/user-not-found' });
      return { uid: 'uid', email, disabled: false };
    },
    async createCustomToken() { tokenCount++; return 'custom-token'; },
  };
  const lib = {
    admin: { auth: () => auth, firestore: { FieldValue: { serverTimestamp: () => 'now' } } },
    db,
    cors: () => false,
    json: (res, code, body) => { res.code = code; res.body = body; },
    normalizeEmail: email => typeof email === 'string' ? email : null,
    roleFor: async () => role,
  };
  const module = { exports: {} };
  const source = fs.readFileSync(path.join(__dirname, '..', 'web', 'api', 'otp-verify.js'), 'utf8');
  vm.runInNewContext(source, {
    module, Buffer, Date, console,
    require(name) {
      if (name === 'crypto') return crypto;
      if (name === './_lib') return lib;
      if (name === './_student_account_access') return { studentAccountAllowed: () => true };
      if (name === './_guidance_authorization') return { readActiveGuidance: async () => active };
      throw new Error(`Unexpected dependency ${name}`);
    },
  });
  return {
    writes,
    get tokenCount() { return tokenCount; },
    async call(body) {
      const res = {};
      await module.exports({ method: 'POST', body }, res);
      return res;
    },
  };
}

test('selected role must match the verified account before token issuance', async () => {
  for (const [actual, selected] of [['student', 'guidance'], ['guidance', 'student']]) {
    const f = fixture({ role: actual });
    const result = await f.call({ email: 'user@gmail.com', code: '123456', expectedRole: selected });
    assert.equal(result.code, 403);
    assert.equal(result.body.error, 'wrong_role');
    assert.equal(f.tokenCount, 0);
    assert.equal(f.writes.length, 0);
  }
});

test('valid roles issue tokens only when Guidance staff is active', async () => {
  for (const role of ['student', 'guidance']) {
    const f = fixture({ role });
    const result = await f.call({ email: 'user@gmail.com', code: '123456', expectedRole: role });
    assert.equal(result.code, 200);
    assert.equal(result.body.role, role);
    assert.equal(f.tokenCount, 1);
  }
  const inactive = fixture({ role: 'guidance', active: false });
  assert.equal((await inactive.call({ email: 'user@gmail.com', code: '123456', expectedRole: 'guidance' })).code, 403);
  assert.equal(inactive.tokenCount, 0);
});

test('invalid and expired OTPs and invalid roles never issue tokens', async () => {
  for (const [options, body, status] of [
    [{}, { email: 'user@gmail.com', code: '000000', expectedRole: 'student' }, 401],
    [{ expired: true }, { email: 'user@gmail.com', code: '123456', expectedRole: 'student' }, 401],
    [{}, { email: 'user@gmail.com', code: '123456', expectedRole: 'admin' }, 400],
  ]) {
    const f = fixture(options);
    assert.equal((await f.call(body)).code, status);
    assert.equal(f.tokenCount, 0);
  }
});

test('Guidance login never creates a missing Firebase account', async () => {
  const f = fixture({ missing: true });
  const result = await f.call({ email: 'user@gmail.com', code: '123456', expectedRole: 'guidance' });
  assert.equal(result.code, 403);
  assert.equal(f.tokenCount, 0);
  assert.equal(f.writes.length, 0);
});
