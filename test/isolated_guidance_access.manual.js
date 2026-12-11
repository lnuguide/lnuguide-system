'use strict';

const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const fs = require('node:fs');
const { spawnSync } = require('node:child_process');
const admin = require('firebase-admin');
const { createGuidanceAccessHandler } = require('../web/api/_guidance_access_handler');

async function main() {
  const projectId = 'lnuguide-invite-test-ad16f2';
  if (process.env.ALLOW_ISOLATED_GUIDANCE_TEST !== projectId ||
      process.env.FIRESTORE_EMULATOR_HOST || process.env.FIREBASE_AUTH_EMULATOR_HOST ||
      !process.env.ISOLATED_SERVICE_ACCOUNT_FILE || !process.env.ISOLATED_WEB_API_KEY) {
    throw new Error('Explicit isolated project, service account, and web API key are required.');
  }
  const credential = JSON.parse(fs.readFileSync(process.env.ISOLATED_SERVICE_ACCOUNT_FILE, 'utf8'));
  if (credential.project_id !== projectId) throw new Error('Credentials are not for the isolated project.');
  admin.initializeApp({ credential: admin.credential.cert(credential), projectId });
  const db = admin.firestore();
  const auth = admin.auth();
  const id = crypto.randomUUID();
  const uid = `phase2-${id}`;
  const email = `lnuguide-test-${id}@gmail.com`;
  const staff = db.collection('staff').doc(email);
  let created = false;
  try {
    await auth.createUser({ uid, email, emailVerified: true });
    created = true;
    const registration = spawnSync(process.execPath, [
      'scripts\\register_guidance.js', uid, email, '--confirm-existing-account',
    ], {
      encoding: 'utf8',
      env: {
        ...process.env,
        GUIDANCE_REGISTRATION_PROJECT: projectId,
        GOOGLE_APPLICATION_CREDENTIALS: process.env.ISOLATED_SERVICE_ACCOUNT_FILE,
      },
    });
    if (registration.error) throw registration.error;
    if (registration.status !== 0) throw new Error(`Registration CLI failed: ${registration.stderr}`);
    const customToken = await auth.createCustomToken(uid, { role: 'guidance', email });
    const response = await fetch(
      `https://identitytoolkit.googleapis.com/v1/accounts:signInWithCustomToken?key=${encodeURIComponent(process.env.ISOLATED_WEB_API_KEY)}`,
      { method: 'POST', headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ token: customToken, returnSecureToken: true }) },
    );
    if (!response.ok) throw new Error(`Firebase custom-token sign-in failed (${response.status}).`);
    const session = await response.json();
    const handler = createGuidanceAccessHandler({ auth, db });
    async function call() {
      const res = {
        setHeader() {}, status(code) { this.code = code; return this; },
        json(body) { this.body = body; return this; }, end() { return this; },
      };
      await handler({ method: 'POST', headers: { authorization: `Bearer ${session.idToken}` }, body: {} }, res);
      return res;
    }
    assert.equal((await call()).code, 200);
    await staff.update({ active: false });
    assert.equal((await call()).code, 403);
    console.log('Isolated Firebase signed in a synthetic account; its existing ID token was denied after deactivation.');
  } finally {
    if (created) {
      const audit = await db.collection('administrativeAudit').where('targetUid', '==', uid).get();
      for (const event of audit.docs) {
        if (event.data().action !== 'guidance_preregistered' || event.data().targetEmail !== email) {
          throw new Error('Unexpected audit record; manual isolated cleanup required.');
        }
        await event.ref.delete();
      }
      await staff.delete();
      await auth.deleteUser(uid);
      console.log('Synthetic isolated account, staff record, and test audit event removed.');
    }
    await admin.app().delete();
  }
}

main().catch((error) => {
  console.error('Isolated Guidance access test failed:', error.message);
  process.exitCode = 1;
});
