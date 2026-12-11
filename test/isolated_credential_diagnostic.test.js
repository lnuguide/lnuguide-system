'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const { createDiagnostic } = require('../scripts/isolated_web/credential_diagnostic');

const now = Date.parse('2026-01-01T00:00:00Z');
const project = 'lnuguide-invite-test-ad16f2';
const email = `test-account@${project}.iam.gserviceaccount.com`;
const keyId = 'a'.repeat(40);
const token = 'b'.repeat(64);
const pair = crypto.generateKeyPairSync('rsa', {
  modulusLength: 2048,
  publicKeyEncoding: { type: 'spki', format: 'pem' },
  privateKeyEncoding: { type: 'pkcs8', format: 'pem' },
});
const credential = {
  type: 'service_account',
  project_id: project,
  client_email: email,
  private_key_id: keyId,
  private_key: pair.privateKey,
};

function fixture() {
  const env = {
    VERCEL_PROJECT_ID: 'prj_clePGir8mEvkIlHmnRSzLMBoAZvF',
    VERCEL_ENV: 'production',
    ISOLATED_DIAGNOSTIC_TOKEN: token,
    ISOLATED_DIAGNOSTIC_EXPIRES_AT: new Date(now + 60000).toISOString(),
    FIREBASE_SERVICE_ACCOUNT: JSON.stringify(credential),
  };
  const calls = { admin: 0, certificates: 0, deleted: 0 };
  const admin = {
    apps: [],
    credential: { cert: (value) => value },
    initializeApp: () => { calls.admin++; },
    app: () => ({ delete: async () => { calls.deleted++; } }),
  };
  const options = {
    env,
    now: () => now,
    adminFactory: () => admin,
    certificates: async (account) => {
      calls.certificates++;
      assert.equal(account, email);
      return { [keyId]: pair.publicKey };
    },
  };
  return { env, calls, options };
}

async function invoke(options, overrides = {}) {
  const req = { method: 'POST', headers: { authorization: `Bearer ${token}` }, ...overrides };
  const res = {
    headers: {},
    setHeader(name, value) { this.headers[name] = value; },
    status(code) { this.code = code; return this; },
    json(body) { this.body = body; return this; },
  };
  await createDiagnostic(options)(req, res);
  return res;
}

test('authorized isolated runtime verifies a matching signed challenge', async () => {
  for (const encoded of [false, true]) {
    const { env, calls, options } = fixture();
    if (encoded) env.FIREBASE_SERVICE_ACCOUNT = Buffer.from(env.FIREBASE_SERVICE_ACCOUNT).toString('base64');
    const res = await invoke(options);
    assert.equal(res.code, 200);
    assert.deepEqual(res.body, {
      verified: true,
      project_id: project,
      service_account: email,
      verification: 'google_published_key_match',
    });
    assert.equal(res.headers['Cache-Control'], 'no-store');
    assert.deepEqual(calls, { admin: 1, certificates: 1, deleted: 1 });
    assert(!JSON.stringify(res.body).includes(pair.privateKey));
  }
});

test('unauthorized and incorrectly scoped requests never inspect credentials', async () => {
  const scenarios = [
    { req: { method: 'GET' } },
    { req: { headers: {} } },
    { req: { headers: { authorization: `Bearer ${'c'.repeat(64)}` } } },
    { env: { ISOLATED_DIAGNOSTIC_TOKEN: 'short' } },
    { env: { VERCEL_PROJECT_ID: 'wrong' } },
    { env: { VERCEL_ENV: 'preview' } },
    { env: { ISOLATED_DIAGNOSTIC_EXPIRES_AT: new Date(now).toISOString() } },
    { env: { ISOLATED_DIAGNOSTIC_EXPIRES_AT: new Date(now + 3600001).toISOString() } },
  ];
  for (const scenario of scenarios) {
    const { env, calls, options } = fixture();
    Object.assign(env, scenario.env);
    Object.defineProperty(env, 'FIREBASE_SERVICE_ACCOUNT', {
      get() { throw new Error('Credential must not be accessed.'); },
    });
    const res = await invoke(options, scenario.req);
    assert.equal(res.code, 404);
    assert.deepEqual(calls, { admin: 0, certificates: 0, deleted: 0 });
  }
});

test('bad credentials, overrides and certificate checks fail closed', async () => {
  const otherPair = crypto.generateKeyPairSync('rsa', {
    modulusLength: 2048,
    publicKeyEncoding: { type: 'spki', format: 'pem' },
    privateKeyEncoding: { type: 'pkcs8', format: 'pem' },
  });
  const scenarios = [
    { credential: { ...credential, project_id: 'production-project' } },
    { credential: { ...credential, client_email: 'test@production-project.iam.gserviceaccount.com' } },
    { credential: { ...credential, private_key_id: 'invalid' } },
    { env: { GOOGLE_CLOUD_PROJECT: 'production-project' } },
    { env: { FIRESTORE_EMULATOR_HOST: 'localhost:8080' } },
    { certificates: async () => ({}) },
    { certificates: async () => ({ [keyId]: otherPair.publicKey }) },
    { certificates: async () => { throw new Error('network error with sensitive details'); } },
  ];
  for (const scenario of scenarios) {
    const { env, options } = fixture();
    Object.assign(env, scenario.env);
    if (scenario.credential) env.FIREBASE_SERVICE_ACCOUNT = JSON.stringify(scenario.credential);
    if (scenario.certificates) options.certificates = scenario.certificates;
    const res = await invoke(options);
    assert.equal(res.code, 503);
    assert.deepEqual(res.body, { error: 'credential_verification_failed' });
  }
});
