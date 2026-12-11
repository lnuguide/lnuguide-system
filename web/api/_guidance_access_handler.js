'use strict';

const { readActiveGuidance } = require('./_guidance_authorization');

function createGuidanceAccessHandler({ auth, db, log = console.error }) {
  return async (req, res) => {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
    res.setHeader('Cache-Control', 'no-store');
    if (req.method === 'OPTIONS') return res.status(204).end();
    if (req.method !== 'POST') return res.status(405).json({ message: 'Method not allowed.' });
    const header = req.headers && req.headers.authorization;
    const match = typeof header === 'string' ? /^Bearer\s+(\S+)$/i.exec(header) : null;
    if (!match) return res.status(401).json({ message: 'Please sign in again.' });
    let actor;
    try {
      actor = await auth.verifyIdToken(match[1], true);
    } catch (error) {
      if (['auth/argument-error', 'auth/id-token-expired', 'auth/id-token-revoked',
        'auth/invalid-id-token', 'auth/user-disabled', 'auth/user-not-found'].includes(error && error.code)) {
        return res.status(401).json({ message: 'Please sign in again.' });
      }
      log('Could not verify Guidance session:', error);
      return res.status(503).json({ message: 'Could not verify your session. Try again.' });
    }
    try {
      if (!await readActiveGuidance(db, actor)) {
        return res.status(403).json({ message: 'Only active Guidance Personnel can access this service.' });
      }
      return res.status(200).json({ canManageStudentStatus: true });
    } catch (error) {
      log('Could not verify Guidance access:', error);
      return res.status(503).json({ message: 'Could not verify your account. Try again.' });
    }
  };
}

module.exports = { createGuidanceAccessHandler };
