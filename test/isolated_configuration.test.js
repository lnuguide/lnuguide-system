'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { initializeIsolatedAdmin } = require('../scripts/isolated_web/_isolation');
const disabled = require('../scripts/isolated_web/disabled_endpoint');
const {
  readIsolatedApiKey, readProductionIdentifiers, verifyNoProductionIdentifiers,
} = require('../scripts/isolated_web/build_validation');

function fakeAdmin() {
  const calls = [];
  return {
    calls, apps: [],
    credential: { cert: (value) => ({ value }) },
    initializeApp: (options) => calls.push(options),
  };
}
const project = 'lnuguide-invite-test-ad16f2';
const valid = { project_id: project, client_email: `test@${project}.iam.gserviceaccount.com` };

test('isolated admin pins project for JSON and base64 credentials', () => {
  for (const raw of [JSON.stringify(valid), Buffer.from(JSON.stringify(valid)).toString('base64')]) {
    const admin = fakeAdmin();
    initializeIsolatedAdmin(admin, { FIREBASE_SERVICE_ACCOUNT: raw });
    assert.equal(admin.calls[0].projectId, project);
    assert.equal(admin.calls[0].credential.value.project_id, project);
  }
});

test('isolated admin rejects invalid, production and already initialized settings', () => {
  for (const env of [
    {},
    { FIREBASE_SERVICE_ACCOUNT: '[SENSITIVE]' },
    { FIREBASE_SERVICE_ACCOUNT: JSON.stringify({ ...valid, project_id: 'lnuguide' }) },
    { FIREBASE_SERVICE_ACCOUNT: JSON.stringify({ ...valid, client_email: 'x@lnuguide.iam.gserviceaccount.com' }) },
    { FIREBASE_SERVICE_ACCOUNT: JSON.stringify(valid), GOOGLE_CLOUD_PROJECT: 'lnuguide' },
    { FIREBASE_SERVICE_ACCOUNT: JSON.stringify(valid), FIRESTORE_EMULATOR_HOST: 'localhost:8080' },
  ]) {
    const admin = fakeAdmin();
    assert.throws(() => initializeIsolatedAdmin(admin, env));
    assert.equal(admin.calls.length, 0);
  }
  const admin = fakeAdmin();
  admin.apps.push({});
  assert.throws(() => initializeIsolatedAdmin(admin, { FIREBASE_SERVICE_ACCOUNT: JSON.stringify(valid) }));
  assert.equal(admin.calls.length, 0);
});

test('disabled email endpoint never reports a successful send', () => {
  const res = {
    setHeader() {},
    status(code) { this.code = code; return this; },
    json(body) { this.body = body; return this; },
  };
  disabled({ method: 'POST' }, res);
  assert.equal(res.code, 503);
  assert.equal(res.body.error, 'isolated_service_disabled');
});

test('isolated output rejects production Firebase configuration', () => {
  const source = `
    projectId: 'production-project',
    authDomain: 'production.example',
    appId: 'production-web-app',
    apiKey: 'production-web-key',
    storageBucket: 'production-bucket',
    messagingSenderId: 'production-sender',
    projectId: 'production-project',
    appId: 'production-android-app',
    apiKey: 'production-android-key',
  `;
  const production = readProductionIdentifiers(source);
  assert.doesNotThrow(() => verifyNoProductionIdentifiers(
    Buffer.from('"production-project-isolated"'), production));
  for (const value of [
    '"production-project"', "'production-project'", 'production.example',
    'production-web-app', 'production-android-app', 'production-web-key',
    'production-android-key', 'production-bucket', 'production-sender',
  ]) {
    assert.throws(() => verifyNoProductionIdentifiers(Buffer.from(value), production));
  }
  assert.throws(() => readProductionIdentifiers('projectId: \'production-project\''));
  assert.equal(readIsolatedApiKey("static const isolatedWebApiKey = 'test-key';"), 'test-key');
  assert.throws(() => readIsolatedApiKey(''));
});
