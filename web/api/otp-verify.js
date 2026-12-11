const crypto = require('crypto');
const { admin, db, cors, json, normalizeEmail, roleFor } = require('./_lib');
const { studentAccountAllowed } = require('./_student_account_access');
const { readActiveGuidance } = require('./_guidance_authorization');

const MAX_ATTEMPTS = 5;
const sha = (value) => crypto.createHash('sha256').update(value).digest('hex');

async function ensureUser(email, allowCreate) {
  try {
    return await admin.auth().getUserByEmail(email);
  } catch (error) {
    if (error.code !== 'auth/user-not-found') throw error;
    if (!allowCreate) return null;
    return admin.auth().createUser({ email, emailVerified: true });
  }
}

module.exports = async (req, res) => {
  if (cors(req, res)) return;
  if (req.method !== 'POST') return json(res, 405, { error: 'method_not_allowed' });

  const email = normalizeEmail(req.body && req.body.email);
  const code = req.body && typeof req.body.code === 'string' ? req.body.code.trim() : '';
  const expectedRole = req.body && req.body.expectedRole;
  if (!email || !/^\d{6}$/.test(code) ||
      (expectedRole !== undefined && !['student', 'guidance'].includes(expectedRole))) {
    return json(res, 400, { error: 'invalid_input', message: 'Enter the 6-digit code.' });
  }

  const ref = db.collection('otpChallenges').doc(sha(email));
  try {
    const result = await db.runTransaction(async (tx) => {
      const snap = await tx.get(ref);
      if (!snap.exists) return { error: 'no_code' };
      const data = snap.data();
      if (Date.now() > data.expiresAt) {
        tx.delete(ref);
        return { error: 'expired' };
      }
      if ((data.attempts || 0) >= MAX_ATTEMPTS) {
        tx.delete(ref);
        return { error: 'locked' };
      }
      const expected = Buffer.from(data.hash, 'hex');
      const actual = Buffer.from(sha(data.salt + code), 'hex');
      if (!crypto.timingSafeEqual(expected, actual)) {
        tx.update(ref, { attempts: (data.attempts || 0) + 1 });
        return { error: 'wrong' };
      }
      tx.delete(ref);
      return { ok: true };
    });

    if (!result.ok) {
      const messages = {
        no_code: 'No active code. Request a new one.',
        expired: 'This code has expired. Request a new one.',
        locked: 'Too many wrong attempts. Request a new code.',
        wrong: 'That code is not correct.',
      };
      return json(res, 401, { error: result.error, message: messages[result.error] });
    }

    const user = await ensureUser(email, expectedRole !== 'guidance');
    if (!user) {
      return json(res, 403, { error: 'account_restricted', message: 'This account is unavailable. Contact the Guidance Office.' });
    }
    if (user.disabled) {
      return json(res, 403, { error: 'account_restricted', message: 'This account is unavailable. Contact the Guidance Office.' });
    }
    const role = await roleFor(email, user.uid);
    if (expectedRole !== undefined && role !== expectedRole) {
      return json(res, 403, { error: 'wrong_role', message: 'This account cannot use the selected login option.' });
    }
    if (role === 'guidance' && !await readActiveGuidance(db, { uid: user.uid, email, role })) {
      return json(res, 403, { error: 'account_restricted', message: 'This account is unavailable. Contact the Guidance Office.' });
    }
    if (role === 'student') {
      const student = await db.collection('students').doc(user.uid).get();
      if (student.exists && !studentAccountAllowed(student.data())) {
        return json(res, 403, { error: 'account_restricted', message: 'This account is unavailable. Contact the Guidance Office.' });
      }
    }
    await db.collection('users').doc(user.uid).set(
      { email, role, lastLoginAt: admin.firestore.FieldValue.serverTimestamp() },
      { merge: true },
    );
    const token = await admin.auth().createCustomToken(user.uid, { role, email });
    return json(res, 200, { token, role });
  } catch (error) {
    console.error('otp-verify failed:', error && error.message);
    return json(res, 500, {
      error: 'verify_failed',
      message: 'We could not verify the code right now. Please try again.',
    });
  }
};
