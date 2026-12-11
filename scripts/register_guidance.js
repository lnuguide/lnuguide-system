'use strict';

const path = require('node:path');
const { createRequire } = require('node:module');
const admin = createRequire(path.join(__dirname, '..', 'web', 'package.json'))('firebase-admin');
const { registerGuidance } = require('./register_guidance_core');

async function main() {
  const projectId = process.env.GUIDANCE_REGISTRATION_PROJECT;
  const loopback = (value) => typeof value === 'string' &&
    /^(localhost|127\.0\.0\.1):[0-9]{1,5}$/.test(value);
  const emulator = loopback(process.env.FIRESTORE_EMULATOR_HOST) &&
    loopback(process.env.FIREBASE_AUTH_EMULATOR_HOST);
  if (!((projectId === 'demo-lnu' && emulator) ||
      (projectId === 'lnuguide-invite-test-ad16f2' &&
        !process.env.FIRESTORE_EMULATOR_HOST && !process.env.FIREBASE_AUTH_EMULATOR_HOST))) {
    throw new Error('Only the demo emulators or explicitly selected isolated Firebase project are permitted.');
  }
  const [uid, email, confirmation] = process.argv.slice(2);
  if (confirmation !== '--confirm-existing-account' || process.argv.length !== 5) {
    throw new Error('Usage: node scripts\\register_guidance.js <existing-uid> <normalized-gmail> --confirm-existing-account');
  }
  console.warn('Experimental: use synthetic test accounts only. Student-session and concurrent sign-in safeguards are not complete.');
  admin.initializeApp({ projectId });
  try {
    const result = await registerGuidance({
      auth: admin.auth(), db: admin.firestore(), uid, email,
      timestamp: () => admin.firestore.FieldValue.serverTimestamp(),
    });
    console.log(`Registered existing Guidance account ${result.uid} in ${projectId}.`);
  } finally {
    await admin.app().delete();
  }
}

main().catch((error) => {
  console.error('Guidance registration failed:', error.message);
  process.exitCode = 1;
});
