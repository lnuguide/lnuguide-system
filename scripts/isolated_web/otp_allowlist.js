'use strict';

const EMAIL = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;

function normalize(value) {
  if (typeof value !== 'string') return null;
  const email = value.trim().toLowerCase();
  return email.length <= 254 && EMAIL.test(email) ? email : null;
}

function guardOtp(recipients, loadHandler, env = process.env) {
  const allowed = Array.isArray(recipients) ? recipients.map(normalize) : [];
  const valid = allowed.length === 2 && allowed.every(Boolean) &&
    new Set(allowed).size === 2;

  return async (req, res) => {
    res.setHeader('Cache-Control', 'no-store');
    if (env.VERCEL_ENV !== 'preview' || !valid) {
      console.error('Isolated OTP endpoint is disabled: invalid Preview configuration.');
      return res.status(503).json({ error: 'isolated_service_disabled' });
    }
    if (req.method === 'OPTIONS') {
      res.setHeader('Access-Control-Allow-Origin', '*');
      res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
      res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
      return res.status(204).end();
    }
    if (req.method !== 'POST') {
      return res.status(405).json({ error: 'method_not_allowed' });
    }
    if (!allowed.includes(normalize(req.body && req.body.email))) {
      return res.status(403).json({ error: 'recipient_not_allowed' });
    }
    return loadHandler()(req, res);
  };
}

module.exports = { guardOtp };
