// Reports only booleans so deployments can be checked without exposing secrets.
const { admin, db, json, brevoKey } = require('./_lib');
const { readActiveGuidance } = require('./_guidance_authorization');

// Anonymous callers only learn that the endpoint is up. Details require the
// ID token of a signed-in Guidance Personnel account.
async function isGuidance(req) {
  const m = /^Bearer (.+)$/.exec(req.headers.authorization || '');
  if (!m) return false;
  try {
    const t = await admin.auth().verifyIdToken(m[1], true);
    return await readActiveGuidance(db, t);
  } catch (error) {
    console.error('Could not authorize health details:', error && error.code || error);
    return false;
  }
}

module.exports = async (req, res) => {
  res.setHeader('Cache-Control', 'no-store');
  if (!(await isGuidance(req))) return json(res, 200, { ok: true });
  const status = { firebaseAuth: false, firestore: false, brevo: false };
  try {
    await admin.auth().listUsers(1);
    status.firebaseAuth = true;
  } catch (e) {
    status.authError = e.code || 'error';
  }
  try {
    await db.collection('_health').doc('ping').set({ at: Date.now() });
    status.firestore = true;
  } catch (e) {
    status.firestoreError = e.code || 'error';
  }
  try {
    const r = await fetch('https://api.brevo.com/v3/account', {
      headers: { 'api-key': brevoKey(), accept: 'application/json' },
    });
    status.brevo = r.ok;
    if (!r.ok) {
      status.brevoStatus = r.status;
      const body = await r.json().catch(() => ({}));
      status.brevoMessage = String(body.message || '').slice(0, 200);
    }
    const s = await fetch('https://api.brevo.com/v3/senders', {
      headers: { 'api-key': brevoKey(), accept: 'application/json' },
    });
    status.sendersStatus = s.status;
    if (s.ok) {
      const list = await s.json().catch(() => ({}));
      const sender = (process.env.BREVO_SENDER || '').match(/[^<\s]+@[^>\s]+/);
      status.senderVerified = (list.senders || []).some(
        (x) => x.active && sender && x.email.toLowerCase() === sender[0].toLowerCase(),
      );
    } else {
      status.sendersMessage = String((await s.json().catch(() => ({}))).message || '').slice(0, 200);
    }
    const key = brevoKey();
    status.brevoKeyKind = key.startsWith('xkeysib-')
      ? 'api-key'
      : key.startsWith('xsmtp-')
        ? 'smtp-key'
        : key
          ? 'unknown'
          : 'missing';
    status.guidanceAdminSet = !!process.env.GUIDANCE_ADMIN_EMAILS;
  } catch (e) {
    status.brevoError = 'network';
  }
  json(res, 200, status);
};
