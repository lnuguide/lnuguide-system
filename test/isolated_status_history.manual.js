'use strict';

const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const fs = require('node:fs');
const admin = require('firebase-admin');

async function main() {
  const projectId = 'lnuguide-invite-test-ad16f2';
  if (process.env.ALLOW_ISOLATED_HISTORY_TEST !== projectId ||
      process.env.FIRESTORE_EMULATOR_HOST || !process.env.ISOLATED_SERVICE_ACCOUNT_FILE) {
    throw new Error('Explicit isolated project and credentials are required; emulators must be disabled.');
  }
  const credentials = JSON.parse(fs.readFileSync(process.env.ISOLATED_SERVICE_ACCOUNT_FILE, 'utf8'));
  if (credentials.project_id !== projectId) throw new Error('Credentials are not for the isolated project.');
  admin.initializeApp({ credential: admin.credential.cert(credentials), projectId });
  const db = admin.firestore();
  const id = `history-test-${crypto.randomUUID()}`;
  const ref = db.collection('administrativeAudit').doc(id);
  let created = false;
  try {
    await ref.create({
      studentUid: id, action: 'student_restriction',
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      marker: 'synthetic-isolated-test',
    });
    created = true;
    const result = await db.collection('administrativeAudit')
      .where('studentUid', '==', id).where('action', '==', 'student_restriction')
      .orderBy('createdAt', 'desc').limit(50).get();
    assert.equal(result.size, 1);
    assert.equal(result.docs[0].id, id);
    assert.equal(result.docs[0].data().marker, 'synthetic-isolated-test');
    console.log('Isolated Firestore student status history query succeeded.');
  } finally {
    if (created) {
      await ref.delete();
      console.log('Synthetic isolated audit record removed.');
    }
    await admin.app().delete();
  }
}

main().catch((error) => {
  console.error('Isolated history test failed:', error.message);
  process.exitCode = 1;
});
