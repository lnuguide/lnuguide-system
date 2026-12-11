'use strict';

const { readActiveGuidance } = require('./_guidance_authorization');

const invalidTokenCodes = new Set([
  'auth/argument-error', 'auth/id-token-expired', 'auth/id-token-revoked',
  'auth/invalid-id-token', 'auth/user-disabled', 'auth/user-not-found',
]);
const restrictedStatuses = new Set(['inactive', 'graduated', 'transferred']);
const knownStatuses = new Set(['pending', 'active', ...restrictedStatuses]);

function createStudentRestrictionHandler({ auth, db, timestamp, log = console.error }) {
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
      if (invalidTokenCodes.has(error && error.code)) {
        return res.status(401).json({ message: 'Please sign in again.' });
      }
      log('Could not verify student restriction session:', error);
      return res.status(503).json({ message: 'Could not verify your session. Try again.' });
    }
    if (!actor || actor.role !== 'guidance' || typeof actor.uid !== 'string' || !actor.uid ||
        typeof actor.email !== 'string' || !actor.email || actor.email.includes('/')) {
      return res.status(403).json({ message: 'Only active Guidance Personnel can restrict student accounts.' });
    }
    const body = req.body;
    if (body && body.action === 'history') {
      if (Object.keys(body).some((key) => !['action', 'studentUid'].includes(key)) ||
          typeof body.studentUid !== 'string' || !body.studentUid ||
          body.studentUid.length > 128 || body.studentUid.includes('/')) {
        return res.status(400).json({ message: 'Invalid student record.' });
      }
      try {
        if (!await readActiveGuidance(db, actor)) {
          return res.status(403).json({ message: 'Only active Guidance Personnel can view status history.' });
        }
        const events = await db.collection('administrativeAudit')
          .where('studentUid', '==', body.studentUid)
          .where('action', '==', 'student_restriction')
          .orderBy('createdAt', 'desc').limit(50).get();
        if (!await readActiveGuidance(db, actor)) {
          return res.status(403).json({ message: 'Guidance authorization has changed.' });
        }
        return res.status(200).json({ events: events.docs.map((event) => {
          const data = event.data();
          if (!data.createdAt || typeof data.createdAt.toMillis !== 'function' ||
              typeof data.actorUid !== 'string' || typeof data.actorEmail !== 'string' ||
              typeof data.previousStatus !== 'string' || typeof data.newStatus !== 'string' ||
              typeof data.reason !== 'string' ||
              (data.verificationReference != null && typeof data.verificationReference !== 'string')) {
            throw new Error('Invalid student status audit record.');
          }
          return {
            actorUid: data.actorUid, actorEmail: data.actorEmail,
            previousStatus: data.previousStatus, newStatus: data.newStatus,
            reason: data.reason, verificationReference: data.verificationReference || null,
            createdAt: data.createdAt.toMillis(), revocationStatus: data.revocationStatus,
          };
        }) });
      } catch (error) {
        log('Could not load student status history:', error);
        return res.status(500).json({ message: 'Could not load status history. Try again.' });
      }
    }
    if (!body || typeof body !== 'object' || Array.isArray(body) ||
        Object.keys(body).some((key) => !['studentUid', 'status', 'reason', 'recordsVerified', 'verificationReference'].includes(key)) ||
        typeof body.studentUid !== 'string' || !body.studentUid || body.studentUid.length > 128 ||
        body.studentUid.includes('/') || !restrictedStatuses.has(body.status) ||
        typeof body.reason !== 'string' || body.reason.trim().length < 10 ||
        body.reason.trim().length > 1000 || body.recordsVerified !== true ||
        typeof body.verificationReference !== 'string' ||
        body.verificationReference.trim().length < 6 ||
        body.verificationReference.trim().length > 200) {
      return res.status(400).json({ message: 'Provide a status, reason, and a reference to the verified official record.' });
    }
    const studentRef = db.collection('students').doc(body.studentUid);
    const auditRef = db.collection('administrativeAudit').doc();
    try {
      const result = await db.runTransaction(async (tx) => {
        const [authorized, student] = await Promise.all([
          readActiveGuidance(db, actor, tx), tx.get(studentRef),
        ]);
        if (!authorized) return 'forbidden';
        if (!student.exists) return 'missing';
        const data = student.data();
        const previous = Object.prototype.hasOwnProperty.call(data, 'accountStatus')
          ? data.accountStatus : data.status === 'verified' ? 'active' : 'pending';
        if (!knownStatuses.has(previous)) return 'invalid_status';
        if (previous !== body.status) {
          tx.update(studentRef, { accountStatus: body.status });
        }
        tx.set(auditRef, {
          action: 'student_restriction', actorUid: actor.uid, actorEmail: actor.email,
          studentUid: body.studentUid, previousStatus: previous, newStatus: body.status,
          reason: body.reason.trim(), recordsVerified: true,
          verificationReference: body.verificationReference.trim(), createdAt: timestamp(),
          revocationStatus: 'pending',
        });
        return 'ok';
      });
      if (result === 'forbidden') return res.status(403).json({ message: 'Only active Guidance Personnel can restrict accounts.' });
      if (result === 'missing') return res.status(404).json({ message: 'Student record not found.' });
      if (result === 'invalid_status') return res.status(409).json({ message: 'The current account status is invalid. Contact support.' });
    } catch (error) {
      log('Could not restrict student account:', error);
      return res.status(500).json({ message: 'Could not change the student status. Try again.' });
    }
    try {
      await auth.revokeRefreshTokens(body.studentUid);
      await auditRef.update({ revocationStatus: 'completed', revokedAt: timestamp() });
    } catch (error) {
      log('Student access is restricted, but session revocation or audit update failed:', error);
      return res.status(503).json({
        message: 'Student access is restricted, but session revocation could not be confirmed. Retry and contact support.',
        restrictionApplied: true,
      });
    }
    return res.status(200).json({ ok: true });
  };
}

module.exports = { createStudentRestrictionHandler };
