'use strict';

// Manual opt-in; this test creates and deletes only its own synthetic account.
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const fs = require('node:fs');
const admin = require('firebase-admin');

async function main() {
  const projectId = 'lnuguide-invite-test-ad16f2';
  if (process.env.ALLOW_ISOLATED_AUTH_TEST !== projectId ||
      process.env.FIREBASE_AUTH_EMULATOR_HOST ||
      !process.env.ISOLATED_SERVICE_ACCOUNT_FILE || !process.env.ISOLATED_WEB_API_KEY) {
    throw new Error('Explicit isolated project, service account, and web API key are required; emulators must be disabled.');
  }
  const credentials = JSON.parse(fs.readFileSync(process.env.ISOLATED_SERVICE_ACCOUNT_FILE, 'utf8'));
  if (credentials.project_id !== projectId) throw new Error('Service account is not for the isolated project.');
  admin.initializeApp({ credential: admin.credential.cert(credentials), projectId });
  const auth = admin.auth();
  const uid = `revocation-test-${crypto.randomUUID()}`;
  let created = false;
  try {
    await auth.createUser({ uid });
    created = true;
    const customToken = await auth.createCustomToken(uid, { role: 'student' });
    const response = await fetch(
      `https://identitytoolkit.googleapis.com/v1/accounts:signInWithCustomToken?key=${encodeURIComponent(process.env.ISOLATED_WEB_API_KEY)}`,
      { method: 'POST', headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ token: customToken, returnSecureToken: true }) },
    );
    if (!response.ok) throw new Error(`Isolated custom-token sign-in failed (${response.status}).`);
    const session = await response.json();
    assert.equal((await auth.verifyIdToken(session.idToken, true)).uid, uid);
    await new Promise((resolve) => setTimeout(resolve, 2100));
    await auth.revokeRefreshTokens(uid);
    await assert.rejects(auth.verifyIdToken(session.idToken, true),
      (error) => error.code === 'auth/id-token-revoked');
    const refresh = await fetch(
      `https://securetoken.googleapis.com/v1/token?key=${encodeURIComponent(process.env.ISOLATED_WEB_API_KEY)}`,
      { method: 'POST', headers: { 'content-type': 'application/x-www-form-urlencoded' },
        body: new URLSearchParams({ grant_type: 'refresh_token', refresh_token: session.refreshToken }) },
    );
    if (refresh.ok) throw new Error('A revoked refresh token unexpectedly succeeded.');
    const error = await refresh.json();
    assert.equal(error.error && error.error.message, 'TOKEN_EXPIRED');
    console.log('Isolated Firebase Authentication rejected the revoked ID token and refresh token.');
  } finally {
    if (created) {
      await auth.deleteUser(uid);
      console.log('Synthetic isolated Authentication account removed.');
    }
    await admin.app().delete();
  }
}

main().catch((error) => {
  console.error('Isolated Authentication revocation test failed:', error.message);
  process.exitCode = 1;
});
