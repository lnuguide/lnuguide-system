'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { createFormResponseHandler } = require('../web/api/_form_response_handler');

function fixture() {
  const docs = new Map([
    ['students/student1', { status: 'verified', yearLevel: 3 }],
    ['forms/form1', { published: true, kind: 'assessment', version: 1 }],
    ['forms/form1/versions/1', {
      number: 1, eligibleYears: [3], startAt: 100, deadlineAt: 200,
      scoringEnabled: false,
      questions: [{ id: 'q1', type: 'shortAnswer', required: true }],
    }],
  ]);
  const ref = (path) => ({
    path,
    collection: (name) => ({ doc: (id) => ref(`${path}/${name}/${id}`) }),
  });
  const db = {
    collection: (name) => ({ doc: (id) => ref(`${name}/${id}`) }),
    runTransaction: async (run) => {
      const writes = [];
      const value = await run({
        get: async (item) => ({
          exists: docs.has(item.path), data: () => docs.get(item.path),
        }),
        set: (item, data) => writes.push([item.path, data]),
      });
      for (const [path, data] of writes) docs.set(path, data);
      return value;
    },
  };
  const auth = {
    verifyIdToken: async (token, checkRevoked) => {
      assert.equal(checkRevoked, true);
      if (token === 'invalid') throw Object.assign(new Error('bad'), { code: 'auth/invalid-id-token' });
      if (token === 'offline') throw new Error('offline');
      return { uid: token, role: token === 'staff' ? 'guidance' : 'student' };
    },
  };
  const logged = [];
  const handler = createFormResponseHandler({
    auth, db, serverTimestamp: () => 'timestamp', now: () => 150,
    log: (...args) => logged.push(args),
  });
  const body = { formId: 'form1', versionNumber: 1, answers: { q1: 'Answer' }, submit: true };
  const call = async (overrides = {}) => {
    const req = {
      method: 'POST', headers: { authorization: 'Bearer student1' }, body,
      ...overrides,
    };
    const res = {
      headers: {},
      setHeader(key, value) { this.headers[key] = value; },
      status(value) { this.code = value; return this; },
      json(value) { this.body = value; return this; },
      end() { return this; },
    };
    await handler(req, res);
    return res;
  };
  return { call, docs, logged, body, db };
}

test('preflight permits bearer token and rejects other methods', async () => {
  const { call } = fixture();
  const preflight = await call({ method: 'OPTIONS', headers: {} });
  assert.equal(preflight.code, 204);
  assert.match(preflight.headers['Access-Control-Allow-Headers'], /Authorization/);
  assert.equal(preflight.headers['Cache-Control'], 'no-store');
  assert.equal((await call({ method: 'GET' })).code, 405);
});

test('requires a valid non-revoked student token and surfaces auth outages', async () => {
  const { call, logged } = fixture();
  assert.equal((await call({ headers: {} })).code, 401);
  assert.equal((await call({ headers: { authorization: 'Bearer invalid' } })).code, 401);
  assert.equal((await call({ headers: { authorization: 'Bearer staff' } })).code, 403);
  assert.equal((await call({ headers: { authorization: 'Bearer offline' } })).code, 503);
  assert.equal(logged.length, 1);
});

test('uses verified identity, rejects spoofing, saves actual responses and blocks duplicates', async () => {
  const { call, docs, body } = fixture();
  assert.equal((await call({ body: { ...body, uid: 'other' } })).code, 400);
  const result = await call();
  assert.equal(result.code, 200);
  assert.equal(result.body.status, 'submitted');
  assert.deepEqual(docs.get('forms/form1/versions/1/responses/student1').answers, { q1: 'Answer' });
  assert.equal((await call()).code, 400);
  assert.equal((await call({ headers: { authorization: 'Bearer another' } })).code, 400);
});

test('rejects invalid and oversized requests without writing', async () => {
  const { call, docs, body } = fixture();
  assert.equal((await call({ body: null })).code, 400);
  assert.equal((await call({ body: { ...body, answers: {} } })).code, 400);
  assert.equal((await call({ body: { ...body, answers: { q1: 'a'.repeat(524288) } } })).code, 413);
  assert.equal(docs.has('forms/form1/versions/1/responses/student1'), false);
});
