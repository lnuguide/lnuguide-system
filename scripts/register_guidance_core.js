'use strict';

async function registerGuidance({ auth, db, uid, email, timestamp }) {
  if (typeof uid !== 'string' || !uid || uid.length > 128 || uid.includes('/') ||
      typeof email !== 'string' || email.length > 254 || email !== email.trim().toLowerCase() ||
      !/^[^@\s/]+@gmail\.com$/.test(email) || typeof timestamp !== 'function') {
    throw new Error('Provide an existing UID and normalized Gmail address.');
  }
  const account = await auth.getUser(uid);
  if (account.uid !== uid || account.email !== email || account.emailVerified !== true || account.disabled) {
    throw new Error('Firebase account is missing, unverified, disabled, or does not match.');
  }
  const staff = db.collection('staff').doc(email);
  const student = db.collection('students').doc(uid);
  const user = db.collection('users').doc(uid);
  const audit = db.collection('administrativeAudit').doc();
  await db.runTransaction(async (tx) => {
    const [existingStaff, existingStudent, existingUser] = await Promise.all([
      tx.get(staff), tx.get(student), tx.get(user),
    ]);
    if (existingStaff.exists) throw new Error('A staff record already exists; no changes made.');
    if (existingStudent.exists || (existingUser.exists && existingUser.data().role !== 'guidance')) {
      throw new Error('An existing student or conflicting user record cannot be converted.');
    }
    if (existingUser.exists && existingUser.data().email !== email) {
      throw new Error('The existing user record email does not match.');
    }
    tx.create(staff, { uid, active: true, role: 'guidance_personnel', createdAt: timestamp() });
    tx.create(audit, {
      action: 'guidance_preregistered', targetUid: uid, targetEmail: email,
      createdAt: timestamp(), source: 'developer_cli',
    });
  });
  return { uid };
}

module.exports = { registerGuidance };
