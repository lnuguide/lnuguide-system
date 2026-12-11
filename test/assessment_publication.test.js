'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { publishAssessment } = require('../web/api/_assessment_publication');
const { AssessmentValidationError } = require('../web/api/_assessment_validation');
const { createEvaluationPublicationHandler } = require('../web/api/_evaluation_publication_handler');

function fixture() {
  const docs = new Map([['assessmentDrafts/a', {
    title: 'Interest', description: '', instructions: '', archived: false,
    questions: [{ prompt: 'Choose', type: 'multipleChoice', required: true, choices: 'One\nTwo' }],
  }]]);
  const ref = (path) => ({
    path, collection: (name) => ({ doc: (id) => ref(`${path}/${name}/${id}`) }),
    get: async () => ({ exists: docs.has(path), data: () => docs.get(path) }),
  });
  const db = {
    collection: (name) => ({ doc: (id) => ref(`${name}/${id}`) }),
    runTransaction: async (run) => {
      const writes = [];
      const result = await run({
        get: async (item) => ({ exists: docs.has(item.path), data: () => docs.get(item.path) }),
        set: (item, value) => writes.push([item.path, value]),
      });
      for (const [path, value] of writes) docs.set(path, value);
      return result;
    },
  };
  return { db, docs, draftId: 'a', expectedVersion: 0, eligibleYears: [1, 3],
    startAt: 100, deadlineAt: 300, now: () => 200, serverTimestamp: () => 'timestamp' };
}

test('assessment publication creates sanitized versioned snapshots and preserves history', async () => {
  const f = fixture();
  assert.deepEqual(await publishAssessment(f), { formId: 'a_a', version: 1 });
  assert.deepEqual(f.docs.get('publishedForms/a_a').eligibleYears, [1, 3]);
  assert.equal(JSON.stringify(f.docs.get('publishedForms/a_a')).includes('isCorrect'), false);
  f.docs.get('assessmentDrafts/a').title = 'Revised';
  await assert.rejects(publishAssessment(f), AssessmentValidationError);
  f.expectedVersion = 1;
  await publishAssessment(f);
  assert.equal(f.docs.get('forms/a_a/versions/1').title, 'Interest');
  assert.equal(f.docs.get('publishedForms/a_a').title, 'Revised');
});

test('invalid assessments cannot be published', async () => {
  for (const mutate of [
    (f) => { f.docs.get('assessmentDrafts/a').archived = true; },
    (f) => { f.eligibleYears = []; },
    (f) => { f.deadlineAt = 100; },
    (f) => { f.docs.get('assessmentDrafts/a').questions[0].choices = 'Only one'; },
  ]) {
    const f = fixture();
    mutate(f);
    const before = structuredClone([...f.docs]);
    await assert.rejects(publishAssessment(f), AssessmentValidationError);
    assert.deepEqual([...f.docs], before);
  }
});

test('publication endpoint requires a verified guidance token', async () => {
  const f = fixture();
  f.docs.set('staff/staff@gmail.com', { uid: 'staff', role: 'guidance_personnel', active: true });
  const response = () => ({
    setHeader() {}, status(code) { this.code = code; return this; },
    json(body) { this.body = body; return this; }, end() { return this; },
  });
  const handler = createEvaluationPublicationHandler({
    db: f.db, serverTimestamp: f.serverTimestamp, now: f.now,
    auth: { verifyIdToken: async (token, revoked) => {
      assert.equal(revoked, true);
      return { uid: token, email: `${token}@gmail.com`, role: token === 'staff' ? 'guidance' : 'student' };
    } },
  });
  const body = { kind: 'assessment', draftId: 'a', expectedVersion: 0,
    eligibleYears: [1], startAt: 100, deadlineAt: 300 };
  const denied = response();
  await handler({ method: 'POST', headers: { authorization: 'Bearer student' }, body }, denied);
  assert.equal(denied.code, 403);
  const deniedDeadline = response();
  await handler({ method: 'POST', headers: { authorization: 'Bearer student' },
    body: { kind: 'assessment', draftId: 'a', expectedVersion: 1,
      action: 'deadline', deadlineAt: 400 } }, deniedDeadline);
  assert.equal(deniedDeadline.code, 403);
  const allowed = response();
  await handler({ method: 'POST', headers: { authorization: 'Bearer staff' }, body }, allowed);
  assert.equal(allowed.code, 200);
  assert.equal(allowed.body.version, 1);
  f.docs.get('staff/staff@gmail.com').active = false;
  const stale = response();
  await handler({ method: 'POST', headers: { authorization: 'Bearer staff' }, body }, stale);
  assert.equal(stale.code, 403);
});

test('publication rechecks active status inside the transaction', async () => {
  const f = fixture();
  f.docs.set('staff/staff@gmail.com', { uid: 'staff', role: 'guidance_personnel', active: true });
  const originalTransaction = f.db.runTransaction;
  f.db.runTransaction = async (fn) => {
    f.docs.get('staff/staff@gmail.com').active = false;
    return originalTransaction(fn);
  };
  const handler = createEvaluationPublicationHandler({
    db: f.db, serverTimestamp: f.serverTimestamp, now: f.now, log: () => {},
    auth: { verifyIdToken: async () => ({ uid: 'staff', email: 'staff@gmail.com', role: 'guidance' }) },
  });
  const res = {
    setHeader() {}, status(code) { this.code = code; return this; },
    json(body) { this.body = body; return this; }, end() { return this; },
  };
  await handler({
    method: 'POST', headers: { authorization: 'Bearer staff' },
    body: { kind: 'assessment', draftId: 'a', expectedVersion: 0,
      eligibleYears: [1], startAt: 100, deadlineAt: 300 },
  }, res);
  assert.equal(res.code, 403);
  assert.equal(f.docs.has('publishedForms/a_a'), false);
});
