'use strict';

const { AssessmentValidationError } = require('./_assessment_validation');
const { saveFormResponse } = require('./_form_responses');

const MAX_BODY_BYTES = 524288;
const authFailureCodes = new Set([
  'auth/argument-error',
  'auth/id-token-expired',
  'auth/id-token-revoked',
  'auth/invalid-id-token',
  'auth/user-disabled',
  'auth/user-not-found',
]);

function createFormResponseHandler({ auth, db, serverTimestamp, now = Date.now, log = console.error }) {
  return async (req, res) => {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
    res.setHeader('Cache-Control', 'no-store');
    if (req.method === 'OPTIONS') return res.status(204).end();
    if (req.method !== 'POST') {
      return res.status(405).json({ error: 'method_not_allowed' });
    }

    const authorization = req.headers && req.headers.authorization;
    const match = typeof authorization === 'string'
      ? /^Bearer ([^\s]+)$/i.exec(authorization)
      : null;
    if (!match) {
      return res.status(401).json({ error: 'unauthenticated', message: 'Please sign in again.' });
    }

    let token;
    try {
      token = await auth.verifyIdToken(match[1], true);
    } catch (error) {
      if (authFailureCodes.has(error && error.code)) {
        return res.status(401).json({ error: 'unauthenticated', message: 'Please sign in again.' });
      }
      log('Could not verify form response token:', error);
      return res.status(503).json({
        error: 'authentication_unavailable',
        message: 'Could not verify your session. Please try again.',
      });
    }
    if (!token || token.role !== 'student' || typeof token.uid !== 'string') {
      return res.status(403).json({ error: 'forbidden', message: 'Only students can answer forms.' });
    }

    const body = req.body;
    if (!body || typeof body !== 'object' || Array.isArray(body) ||
        Object.keys(body).some((key) => !['formId', 'versionNumber', 'answers', 'submit'].includes(key))) {
      return res.status(400).json({ error: 'invalid_request', message: 'The response request is invalid.' });
    }
    if (Buffer.byteLength(JSON.stringify(body), 'utf8') > MAX_BODY_BYTES) {
      return res.status(413).json({ error: 'too_large', message: 'The response is too large.' });
    }
    try {
      const result = await saveFormResponse({
        db,
        user: { uid: token.uid, role: token.role },
        formId: body.formId,
        versionNumber: body.versionNumber,
        answers: body.answers,
        submit: body.submit,
        now,
        serverTimestamp,
      });
      return res.status(200).json(result);
    } catch (error) {
      if (error instanceof AssessmentValidationError) {
        return res.status(400).json({ error: 'invalid_response', message: error.message });
      }
      log('Could not save form response:', error);
      return res.status(500).json({
        error: 'save_failed',
        message: 'Could not save your response. Please try again.',
      });
    }
  };
}

module.exports = { createFormResponseHandler };
