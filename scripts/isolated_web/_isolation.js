'use strict';

const PROJECT = 'lnuguide-invite-test-ad16f2';

function initializeIsolatedAdmin(admin, env) {
  if (env.FIRESTORE_EMULATOR_HOST || env.FIREBASE_AUTH_EMULATOR_HOST) {
    throw new Error('Emulator overrides are not allowed in the isolated deployment.');
  }
  for (const name of ['GOOGLE_CLOUD_PROJECT', 'GCLOUD_PROJECT']) {
    if (env[name] && env[name] !== PROJECT) {
      throw new Error('Cloud project override does not match the isolated project.');
    }
  }
  if (admin.apps.length) throw new Error('Firebase Admin was initialized before isolation validation.');
  const raw = env.FIREBASE_SERVICE_ACCOUNT;
  if (typeof raw !== 'string' || !raw.trim()) {
    throw new Error('Isolated Firebase service account is missing.');
  }
  let credential;
  try {
    const text = raw.trim().startsWith('{')
      ? raw
      : Buffer.from(raw, 'base64').toString('utf8');
    credential = JSON.parse(text);
  } catch {
    throw new Error('Isolated Firebase service account is invalid.');
  }
  if (!credential || credential.project_id !== PROJECT ||
      typeof credential.client_email !== 'string' ||
      !credential.client_email.endsWith(`@${PROJECT}.iam.gserviceaccount.com`)) {
    throw new Error('Firebase service account is not from the isolated project.');
  }
  admin.initializeApp({ credential: admin.credential.cert(credential), projectId: PROJECT });
}

module.exports = { initializeIsolatedAdmin };
