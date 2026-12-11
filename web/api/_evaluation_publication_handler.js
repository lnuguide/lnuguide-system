'use strict';

const { AssessmentValidationError } = require('./_assessment_validation');
const { publishEvaluation } = require('./_evaluation_publication');
const { publishAssessment } = require('./_assessment_publication');
const { changeFormState, permanentlyDeleteForm } = require('./_form_lifecycle');
const { updateFormDeadline } = require('./_form_deadline');
const { readActiveGuidance, requireActiveGuidance, GuidanceAuthorizationError } = require('./_guidance_authorization');

const invalidTokenCodes = new Set([
  'auth/argument-error',
  'auth/id-token-expired',
  'auth/id-token-revoked',
  'auth/invalid-id-token',
  'auth/user-disabled',
  'auth/user-not-found',
]);

function createEvaluationPublicationHandler({ auth, db, serverTimestamp, now = Date.now, log = console.error }) {
  return async (req, res) => {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
    res.setHeader('Cache-Control', 'no-store');
    if (req.method === 'OPTIONS') return res.status(204).end();
    if (req.method !== 'POST') return res.status(405).json({ error: 'method_not_allowed' });

    const header = req.headers && req.headers.authorization;
    const match = typeof header === 'string' ? /^Bearer ([^\s]+)$/i.exec(header) : null;
    if (!match) {
      return res.status(401).json({ error: 'unauthenticated', message: 'Please sign in again.' });
    }
    let token;
    try {
      token = await auth.verifyIdToken(match[1], true);
    } catch (error) {
      if (invalidTokenCodes.has(error && error.code)) {
        return res.status(401).json({ error: 'unauthenticated', message: 'Please sign in again.' });
      }
      log('Could not verify evaluation publication token:', error);
      return res.status(503).json({
        error: 'authentication_unavailable',
        message: 'Could not verify your session. Please try again.',
      });
    }
    if (!token || token.role !== 'guidance' || typeof token.uid !== 'string' || !token.uid) {
      return res.status(403).json({ error: 'forbidden', message: 'Only Guidance Personnel can publish evaluations.' });
    }
    try {
      if (!await readActiveGuidance(db, token)) {
        return res.status(403).json({ error: 'forbidden', message: 'Only active Guidance Personnel can manage forms.' });
      }
    } catch (error) {
      log('Could not verify Guidance account status:', error);
      return res.status(503).json({ error: 'authorization_unavailable', message: 'Could not verify your account. Please try again.' });
    }
    const body = req.body;
    if (!body || typeof body !== 'object' || Array.isArray(body) ||
        !['assessment', 'evaluation'].includes(body.kind) ||
        Object.keys(body).some((key) => !['kind', 'draftId', 'expectedVersion', 'eligibleYears', 'startAt', 'deadlineAt', 'action'].includes(key))) {
      return res.status(400).json({ error: 'invalid_request', message: 'The publication request is invalid.' });
    }
    try {
      const publish = body.kind === 'assessment' ? publishAssessment : publishEvaluation;
      const operation = body.action === undefined ? publish :
        body.action === 'destroy' ? permanentlyDeleteForm :
        body.action === 'deadline' ? updateFormDeadline : changeFormState;
      const result = await operation({
        db, draftId: body.draftId, expectedVersion: body.expectedVersion,
        kind: body.kind, action: body.action,
        eligibleYears: body.eligibleYears, startAt: body.startAt, deadlineAt: body.deadlineAt, now, serverTimestamp,
        authorize: (tx) => requireActiveGuidance(db, token, tx),
      });
      return res.status(200).json(result);
    } catch (error) {
      if (error instanceof GuidanceAuthorizationError) {
        return res.status(403).json({ error: 'forbidden', message: 'Your Guidance account is no longer active.' });
      }
      if (error instanceof AssessmentValidationError) {
        return res.status(400).json({ error: 'invalid_form', message: error.message });
      }
      log('Could not publish evaluation:', error);
      return res.status(500).json({
        error: 'publication_failed',
        message: 'Could not publish the evaluation. Please try again.',
      });
    }
  };
}

module.exports = { createEvaluationPublicationHandler };
