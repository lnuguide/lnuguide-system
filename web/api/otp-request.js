const crypto = require('crypto');
const { FieldValue } = require('firebase-admin/firestore');
const { db, cors, json, normalizeEmail, senderParts, brevoKey, ALLOWED_DOMAIN } = require('./_lib');

const CODE_TTL_MS = 10 * 60 * 1000;
const RESEND_COOLDOWN_MS = 60 * 1000;
const WINDOW_MS = 60 * 60 * 1000;
const MAX_SENDS_PER_WINDOW = 5;

const sha = (value) => crypto.createHash('sha256').update(value).digest('hex');

const wait = (ms) => new Promise((r) => setTimeout(r, ms));

async function sendEmail(email, code) {
  // Brevo can answer 401/403/5xx briefly while its settings propagate.
  let lastStatus = 0;
  for (let attempt = 0; attempt < 4; attempt++) {
    lastStatus = await sendOnce(email, code);
    if (lastStatus >= 200 && lastStatus < 300) return;
    if (lastStatus === 400 || lastStatus === 404) break;
    await wait(700);
  }
  throw new Error(`Brevo responded with ${lastStatus}`);
}

async function sendOnce(email, code) {
  const sender = senderParts();
  const response = await fetch('https://api.brevo.com/v3/smtp/email', {
    method: 'POST',
    headers: {
      'api-key': brevoKey(),
      'content-type': 'application/json',
      accept: 'application/json',
    },
    body: JSON.stringify({
      sender,
      to: [{ email }],
      subject: `Your LNUGuide verification code: ${code}`,
      textContent:
        `Your LNUGuide verification code is ${code}.\n\n` +
        'It expires in 10 minutes. If you did not request it, ignore this email.',
      htmlContent:
        '<div style="font-family:Arial,sans-serif;max-width:420px">' +
        '<h2 style="color:#800000;margin:0 0 12px">LNUGuide</h2>' +
        '<p>Your verification code is:</p>' +
        `<p style="font-size:32px;letter-spacing:6px;font-weight:700;margin:8px 0">${code}</p>` +
        '<p style="color:#555">It expires in 10 minutes. If you did not request it, you can ignore this email.</p>' +
        '</div>',
    }),
  });
  return response.status;
}

module.exports = async (req, res) => {
  if (cors(req, res)) return;
  if (req.method !== 'POST') return json(res, 405, { error: 'method_not_allowed' });

  const email = normalizeEmail(req.body && req.body.email);
  if (!email) {
    return json(res, 400, {
      error: 'invalid_email',
      message: `Use your @${ALLOWED_DOMAIN} email address.`,
    });
  }

  const ref = db.collection('otpChallenges').doc(sha(email));
  const now = Date.now();
  const code = String(crypto.randomInt(0, 1000000)).padStart(6, '0');
  const salt = crypto.randomBytes(16).toString('hex');

  try {
    const blocked = await db.runTransaction(async (tx) => {
      const snap = await tx.get(ref);
      const data = snap.exists ? snap.data() : {};
      const inWindow = data.windowStart && now - data.windowStart < WINDOW_MS;
      const windowStart = inWindow ? data.windowStart : now;
      const sends = inWindow ? data.sends || 0 : 0;
      if (data.lastSentAt && now - data.lastSentAt < RESEND_COOLDOWN_MS) {
        return { wait: Math.ceil((RESEND_COOLDOWN_MS - (now - data.lastSentAt)) / 1000) };
      }
      if (sends >= MAX_SENDS_PER_WINDOW) return { limit: true };
      tx.set(ref, {
        hash: sha(salt + code),
        salt,
        expiresAt: now + CODE_TTL_MS,
        attempts: 0,
        lastSentAt: now,
        windowStart,
        sends: sends + 1,
      });
      return null;
    });

    if (blocked && blocked.wait) {
      return json(res, 429, {
        error: 'cooldown',
        retryAfter: blocked.wait,
        message: `Please wait ${blocked.wait}s before requesting another code.`,
      });
    }
    if (blocked && blocked.limit) {
      return json(res, 429, {
        error: 'too_many_requests',
        message: 'Too many codes requested. Try again in an hour.',
      });
    }

    try {
      await sendEmail(email, code);
    } catch (sendError) {
      // A failed delivery must not use up the user's hourly allowance.
      await ref.set({ lastSentAt: 0, sends: FieldValue.increment(-1) }, { merge: true });
      throw sendError;
    }
    return json(res, 200, { ok: true, expiresInSeconds: CODE_TTL_MS / 1000 });
  } catch (error) {
    console.error('otp-request failed:', error && error.message);
    return json(res, 502, {
      error: 'send_failed',
      message: 'We could not send the code right now. Please try again.',
    });
  }
};
