'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { studentAccountAllowed, studentVerifiedAndActive } = require('../web/api/_student_account_access');
const { checkSubmissionEligibility, AssessmentValidationError } = require('../web/api/_assessment_validation');
const { createGuidanceDirectoryHandler } = require('../web/api/_guidance_directory_handler');

test('student account access preserves legacy behavior and denies unknown statuses', () => {
  for (const status of ['inactive', 'graduated', 'transferred', 'unknown', null]) {
    assert.equal(studentAccountAllowed({ status: 'verified', accountStatus: status }), false);
    assert.equal(studentVerifiedAndActive({ status: 'verified', accountStatus: status }), false);
  }
  assert.equal(studentAccountAllowed({ status: 'verified' }), true);
  assert.equal(studentVerifiedAndActive({ status: 'verified' }), true);
  assert.equal(studentAccountAllowed({ status: 'pending', accountStatus: 'pending' }), true);
  assert.equal(studentVerifiedAndActive({ status: 'verified', accountStatus: 'pending' }), false);
  assert.equal(studentVerifiedAndActive({ status: 'verified', accountStatus: 'active' }), true);
  assert.equal(studentAccountAllowed(null), false);
});

test('form submissions reject restricted and nonactive accounts', () => {
  const context = {
    user: { uid: 'student', role: 'student' },
    student: { status: 'verified', yearLevel: 1 },
    form: { published: true, kind: 'assessment', version: 1 },
    version: { number: 1, eligibleYears: [1], startAt: 1, deadlineAt: 10 },
    now: 5,
  };
  assert.doesNotThrow(() => checkSubmissionEligibility(context));
  assert.doesNotThrow(() => checkSubmissionEligibility({
    ...context, student: { ...context.student, accountStatus: 'active' },
  }));
  for (const accountStatus of ['pending', 'inactive', 'graduated', 'transferred', 'unknown', null]) {
    assert.throws(() => checkSubmissionEligibility({
      ...context, student: { ...context.student, accountStatus },
    }), AssessmentValidationError);
  }
});

test('guidance directory denies a restricted student with an otherwise valid token', async () => {
  let accountStatus = 'graduated';
  const handler = createGuidanceDirectoryHandler({
    auth: { verifyIdToken: async () => ({ uid: 's', role: 'student' }) },
    db: { collection: (name) => {
      if (name === 'students') return { doc: () => ({ get: async () => ({
        exists: true, data: () => ({ status: 'verified', accountStatus }),
      }) }) };
      return { where: () => ({ get: async () => ({ docs: [] }) }) };
    } },
    roleFor: async () => 'guidance',
  });
  async function call() {
    const res = {
      setHeader() {}, status(code) { this.code = code; return this; },
      json(body) { this.body = body; return this; }, end() { return this; },
    };
    await handler({ method: 'GET', headers: { authorization: 'Bearer test' } }, res);
    return res.code;
  }
  assert.equal(await call(), 403);
  accountStatus = 'active';
  assert.equal(await call(), 200);
});
