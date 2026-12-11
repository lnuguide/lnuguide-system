'use strict';

const { studentVerifiedAndActive } = require('./_student_account_access');
const { readActiveGuidance } = require('./_guidance_authorization');

const invalidTokenCodes = new Set([
  'auth/argument-error', 'auth/id-token-expired', 'auth/id-token-revoked',
  'auth/invalid-id-token', 'auth/user-disabled', 'auth/user-not-found',
]);

function createGuidanceDirectoryHandler({ auth, db, log = console.error }) {
  return async (req, res) => {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Methods', 'GET, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Authorization');
    res.setHeader('Cache-Control', 'no-store');
    if (req.method === 'OPTIONS') return res.status(204).end();
    if (req.method !== 'GET') return res.status(405).json({ error: 'method_not_allowed' });
    const header = req.headers && req.headers.authorization;
    const match = typeof header === 'string' ? /^Bearer ([^\s]+)$/i.exec(header) : null;
    if (!match) return res.status(401).json({ message: 'Please sign in again.' });
    let token;
    try {
      token = await auth.verifyIdToken(match[1], true);
    } catch (error) {
      if (invalidTokenCodes.has(error && error.code)) {
        return res.status(401).json({ message: 'Please sign in again.' });
      }
      log('Could not verify directory session:', error);
      return res.status(503).json({ message: 'Could not verify your session. Try again.' });
    }
    if (!token || token.role !== 'student' || typeof token.uid !== 'string') {
      return res.status(403).json({ message: 'Only verified students can view the Guidance directory.' });
    }
    try {
      const student = await db.collection('students').doc(token.uid).get();
      if (!student.exists || !studentVerifiedAndActive(student.data())) {
        return res.status(403).json({ message: 'A verified student profile is required.' });
      }
      const users = await db.collection('users').where('role', '==', 'guidance').get();
      const staff = [];
      for (const user of users.docs) {
        const email = user.data().email;
        if (typeof email !== 'string' || email.length === 0) {
          log('Guidance account has invalid email:', user.id);
          continue;
        }
        if (!await readActiveGuidance(db, { uid: user.id, email, role: 'guidance' })) continue;
        const profile = await db.collection('guidanceProfiles').doc(user.id).get();
        const name = profile.exists ? profile.data().fullName : null;
        if (name !== null && (typeof name !== 'string' || name.trim().length < 2 || name.length > 100)) {
          throw new Error('Invalid Guidance profile name.');
        }
        staff.push({ uid: user.id, email, name: name === null ? null : name.trim() });
      }
      staff.sort((a, b) => (a.name || a.email).localeCompare(b.name || b.email) || a.email.localeCompare(b.email));
      return res.status(200).json({ staff });
    } catch (error) {
      log('Could not load Guidance directory:', error);
      return res.status(500).json({ message: 'Could not load Guidance Personnel. Try again.' });
    }
  };
}

module.exports = { createGuidanceDirectoryHandler };
