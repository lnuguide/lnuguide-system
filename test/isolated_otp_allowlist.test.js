'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { guardOtp } = require('../scripts/isolated_web/otp_allowlist');

const recipients = ['student@example.test', 'staff@example.test'];

function response() {
  return {
    headers: {},
    setHeader(name, value) { this.headers[name] = value; },
    status(code) { this.code = code; return this; },
    json(body) { this.body = body; return this; },
    end() { return this; },
  };
}

for (const endpoint of ['request', 'verify']) {
  test(`${endpoint} rejects unapproved recipients before loading the handler`, async () => {
    let loads = 0;
    const handler = guardOtp(recipients, () => {
      loads++;
      return () => { throw new Error('must not run'); };
    }, { VERCEL_ENV: 'preview' });
    for (const email of ['other@example.test', '', null, 'student@example.test.evil']) {
      const res = response();
      await handler({ method: 'POST', body: { email } }, res);
      assert.equal(res.code, 403);
      assert.equal(res.body.error, 'recipient_not_allowed');
    }
    assert.equal(loads, 0);
  });

  test(`${endpoint} allows only configured recipients in Preview`, async () => {
    const calls = [];
    const handler = guardOtp(recipients, () => (req, res) => {
      calls.push(req.body.email);
      return res.status(200).json({ ok: true });
    }, { VERCEL_ENV: 'preview' });
    for (const email of [' Student@Example.Test ', 'staff@example.test']) {
      const res = response();
      await handler({ method: 'POST', body: { email } }, res);
      assert.equal(res.code, 200);
    }
    assert.equal(calls.length, 2);
  });
}

test('missing, malformed, duplicate or non-Preview configuration fails closed', async () => {
  const cases = [
    [undefined, 'preview'],
    [[], 'preview'],
    [['student@example.test'], 'preview'],
    [['student@example.test', 'invalid'], 'preview'],
    [['student@example.test', 'STUDENT@example.test'], 'preview'],
    [recipients, undefined],
    [recipients, 'production'],
    [recipients, 'development'],
  ];
  for (const [list, environment] of cases) {
    let loaded = false;
    const handler = guardOtp(list, () => { loaded = true; }, { VERCEL_ENV: environment });
    const res = response();
    await handler({ method: 'POST', body: { email: recipients[0] } }, res);
    assert.equal(res.code, 503);
    assert.equal(loaded, false);
  }
});

test('preflight and unsupported methods never load an OTP handler', async () => {
  const handler = guardOtp(recipients, () => { throw new Error('must not load'); },
    { VERCEL_ENV: 'preview' });
  const options = response();
  await handler({ method: 'OPTIONS' }, options);
  assert.equal(options.code, 204);
  const get = response();
  await handler({ method: 'GET' }, get);
  assert.equal(get.code, 405);
});
