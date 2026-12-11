'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { createGuidanceDirectoryHandler } = require('../web/api/_guidance_directory_handler');

function fixture() {
  const db = {
    collection: (name) => name === 'students'
      ? { doc: () => ({ get: async () => ({ exists: true, data: () => ({ status: 'verified' }) }) }) }
      : name === 'guidanceProfiles'
      ? { doc: (id) => ({ get: async () => id === 'g'
        ? { exists: true, data: () => ({ fullName: '  Alex Smith  ', contactNumber: 'private', photoBase64: 'private' }) }
        : { exists: false } }) }
      : name === 'staff'
      ? { doc: (email) => ({ get: async () => ({
        exists: true, data: () => ({
          uid: email.split('@')[0], active: email !== 'revoked@example.com', role: 'guidance_personnel',
        }),
      }) }) }
      : { where: () => ({ get: async () => ({ docs: [
        { id: 'g', data: () => ({ email: 'g@example.com', role: 'guidance', secret: 'private' }) },
        { id: 'unnamed', data: () => ({ email: 'unnamed@example.com', role: 'guidance' }) },
        { id: 'revoked', data: () => ({ email: 'revoked@example.com' }) },
      ] }) }) },
  };
  const auth = { verifyIdToken: async (token, revoked) => {
    assert.equal(revoked, true);
    if (token === 'invalid') throw Object.assign(new Error('invalid'), { code: 'auth/invalid-id-token' });
    return { uid: token, role: token === 'staff' ? 'guidance' : 'student' };
  } };
  const handler = createGuidanceDirectoryHandler({
    auth, db,
  });
  async function call(token, method = 'GET') {
    const res = {
      setHeader() {}, status(code) { this.code = code; return this; },
      json(value) { this.body = value; return this; }, end() { return this; },
    };
    await handler({ method, headers: token ? { authorization: `Bearer ${token}` } : {} }, res);
    return res;
  }
  return { call };
}

test('directory requires a verified student and exposes only authorized contacts', async () => {
  const { call } = fixture();
  assert.equal((await call(null)).code, 401);
  assert.equal((await call('invalid')).code, 401);
  assert.equal((await call('staff')).code, 403);
  assert.equal((await call('student', 'POST')).code, 405);
  const response = await call('student');
  assert.equal(response.code, 200);
  assert.deepEqual(response.body, { staff: [
    { uid: 'g', email: 'g@example.com', name: 'Alex Smith' },
    { uid: 'unnamed', email: 'unnamed@example.com', name: null },
  ] });
});
