'use strict';

const crypto = require('node:crypto');
const https = require('node:https');
const { initializeIsolatedAdmin } = require('./_isolation');

const project = 'lnuguide-invite-test-ad16f2';
const vercelProject = 'prj_clePGir8mEvkIlHmnRSzLMBoAZvF';
const accountPattern = /^[a-z0-9][a-z0-9-]{4,28}[a-z0-9]@lnuguide-invite-test-ad16f2\.iam\.gserviceaccount\.com$/;
const maxLifetimeMs = 60 * 60 * 1000;

function fetchCertificates(email) {
  return new Promise((resolve, reject) => {
    const request = https.get({
      hostname: 'www.googleapis.com',
      path: `/service_accounts/v1/metadata/x509/${encodeURIComponent(email)}`,
      timeout: 5000,
      headers: { 'Cache-Control': 'no-cache' },
    }, (response) => {
      if (response.statusCode !== 200) {
        response.resume();
        reject(new Error('Certificate lookup failed.'));
        return;
      }
      let size = 0;
      const chunks = [];
      response.on('data', (chunk) => {
        size += chunk.length;
        if (size > 128 * 1024) {
          response.destroy(new Error('Certificate response too large.'));
          return;
        }
        chunks.push(chunk);
      });
      response.on('error', reject);
      response.on('end', () => {
        try {
          resolve(JSON.parse(Buffer.concat(chunks).toString('utf8')));
        } catch {
          reject(new Error('Invalid certificate response.'));
        }
      });
    });
    request.on('timeout', () => request.destroy(new Error('Certificate lookup timed out.')));
    request.on('error', reject);
  });
}

function createDiagnostic({ env, adminFactory, certificates, now }) {
  return async (req, res) => {
    res.setHeader('Cache-Control', 'no-store');
    res.setHeader('X-Content-Type-Options', 'nosniff');
    const secret = env.ISOLATED_DIAGNOSTIC_TOKEN;
    const header = req.headers.authorization;
    const expiry = Date.parse(env.ISOLATED_DIAGNOSTIC_EXPIRES_AT || '');
    const currentTime = now();
    if (req.method !== 'POST' ||
        env.VERCEL_PROJECT_ID !== vercelProject ||
        env.VERCEL_ENV !== 'production' ||
        typeof secret !== 'string' || !/^[0-9a-f]{64}$/.test(secret) ||
        typeof header !== 'string' || !/^Bearer [0-9a-f]{64}$/.test(header) ||
        !Number.isFinite(expiry) || expiry <= currentTime ||
        expiry > currentTime + maxLifetimeMs ||
        !crypto.timingSafeEqual(Buffer.from(header.slice(7)), Buffer.from(secret))) {
      return res.status(404).json({ error: 'not_found' });
    }

    try {
      const raw = env.FIREBASE_SERVICE_ACCOUNT;
      if (typeof raw !== 'string' || !raw.trim()) throw new Error('Missing credential.');
      const text = raw.trim().startsWith('{') ? raw : Buffer.from(raw, 'base64').toString('utf8');
      const credential = JSON.parse(text);
      if (!credential || credential.type !== 'service_account' ||
          credential.project_id !== project ||
          typeof credential.client_email !== 'string' || !accountPattern.test(credential.client_email) ||
          typeof credential.private_key_id !== 'string' || !/^[0-9a-f]{40}$/.test(credential.private_key_id) ||
          typeof credential.private_key !== 'string') {
        throw new Error('Invalid credential.');
      }

      const admin = adminFactory();
      initializeIsolatedAdmin(admin, env);
      try {
        const keys = await certificates(credential.client_email);
        const publicCertificate = keys && Object.hasOwn(keys, credential.private_key_id)
          ? keys[credential.private_key_id] : null;
        if (typeof publicCertificate !== 'string') throw new Error('Key not published.');
        const challenge = crypto.randomBytes(32);
        const signature = crypto.sign('sha256', challenge, credential.private_key);
        if (!crypto.verify('sha256', challenge, publicCertificate, signature)) {
          throw new Error('Credential key mismatch.');
        }
      } finally {
        await admin.app().delete();
      }
      return res.status(200).json({
        verified: true,
        project_id: project,
        service_account: credential.client_email,
        verification: 'google_published_key_match',
      });
    } catch {
      console.error('Isolated credential diagnostic verification failed.');
      return res.status(503).json({ error: 'credential_verification_failed' });
    }
  };
}

const handler = createDiagnostic({
  env: process.env,
  adminFactory: () => require('firebase-admin'),
  certificates: fetchCertificates,
  now: Date.now,
});

module.exports = handler;
module.exports.createDiagnostic = createDiagnostic;
