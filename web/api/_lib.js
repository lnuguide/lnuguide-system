// Shared helpers for the OTP endpoints. Secrets come only from environment
// variables and are never returned to the client.
const admin = require('firebase-admin');

if (!admin.apps.length) {
  const raw = process.env.FIREBASE_SERVICE_ACCOUNT;
  if (!raw) throw new Error('FIREBASE_SERVICE_ACCOUNT is not configured');
  const text = raw.trim().startsWith('{')
    ? raw
    : Buffer.from(raw, 'base64').toString('utf8');
  admin.initializeApp({ credential: admin.credential.cert(JSON.parse(text)) });
}

const db = admin.firestore();
const ALLOWED_DOMAIN = (process.env.ALLOWED_EMAIL_DOMAIN || 'gmail.com')
  .trim()
  .toLowerCase();

function cors(req, res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
  res.setHeader('Cache-Control', 'no-store');
  if (req.method === 'OPTIONS') {
    res.status(204).end();
    return true;
  }
  return false;
}

function json(res, status, body) {
  res.status(status).json(body);
}

function normalizeEmail(value) {
  if (typeof value !== 'string') return null;
  const email = value.trim().toLowerCase();
  if (email.length > 254 || !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) {
    return null;
  }
  return email.endsWith('@' + ALLOWED_DOMAIN) ? email : null;
}

function guidanceEmails() {
  return (process.env.GUIDANCE_ADMIN_EMAILS || '')
    .split(',')
    .map((e) => e.trim().toLowerCase())
    .filter(Boolean);
}

async function roleFor(email, uid) {
  if (guidanceEmails().includes(email)) return 'guidance';
  const staff = await db.collection('staff').doc(email).get();
  if (staff.exists) return 'guidance';
  if (uid) {
    const user = await db.collection('users').doc(uid).get();
    if (user.exists && user.data().role === 'guidance') return 'guidance';
  }
  return 'student';
}

function senderParts() {
  const raw = (process.env.BREVO_SENDER || '').trim();
  const match = raw.match(/^(.*)<([^>]+)>$/);
  return match
    ? { name: match[1].trim() || 'LNUGuide', email: match[2].trim() }
    : { name: 'LNUGuide', email: raw };
}

function brevoKey() {
  return (process.env.BREVO_API_KEY || '').trim().replace(/^["']|["']$/g, '');
}

module.exports = {
  brevoKey,
  admin,
  db,
  cors,
  json,
  normalizeEmail,
  roleFor,
  senderParts,
  ALLOWED_DOMAIN,
};
