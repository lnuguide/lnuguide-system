'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { saveFormResponse } = require('../web/api/_form_responses');
const { AssessmentValidationError } = require('../web/api/_assessment_validation');

class FakeDb {
  constructor() {
    this.documents = new Map();
  }
  collection(path) {
    return {
      doc: (id) => this.ref(`${path}/${id}`),
    };
  }
  ref(path) {
    return {
      path,
      collection: (name) => this.collection(`${path}/${name}`),
    };
  }
  async runTransaction(fn) {
    const writes = [];
    const result = await fn({
      get: async (ref) => ({
        exists: this.documents.has(ref.path),
        data: () => this.documents.get(ref.path),
      }),
      set: (ref, value) => writes.push([ref.path, value]),
    });
    for (const [path, value] of writes) this.documents.set(path, value);
    return result;
  }
}

function fixture() {
  const db = new FakeDb();
  db.documents.set('students/student1', { status: 'verified', yearLevel: 3 });
  db.documents.set('forms/form1', { published: true, kind: 'assessment', version: 1 });
  db.documents.set('forms/form1/versions/1', {
    number: 1, eligibleYears: [3], startAt: 100, deadlineAt: 200,
    scoringEnabled: true,
    questions: [{
      id: 'q1', type: 'multipleChoice', required: true, points: 2,
      choices: [{ id: 'a', isCorrect: true }, { id: 'b', isCorrect: false }],
    }],
  });
  return {
    db, user: { uid: 'student1', role: 'student' }, formId: 'form1',
    versionNumber: 1, answers: {}, submit: false, now: () => 150,
    serverTimestamp: () => 'server-time',
  };
}

test('persists actual draft and final answers and prevents edits or duplicate submission', async () => {
  const args = fixture();
  const path = 'forms/form1/versions/1/responses/student1';
  const draft = await saveFormResponse(args);
  assert.equal(draft.answeredCount, 0);
  assert.equal(draft.score, null);
  assert.deepEqual(args.db.documents.get(path).answers, {});
  await assert.rejects(saveFormResponse({ ...args, submit: true }), AssessmentValidationError);
  assert.equal(args.db.documents.get(path).status, 'draft');
  const submitted = await saveFormResponse({ ...args, answers: { q1: ['a'] }, submit: true });
  assert.equal(submitted.score, 2);
  assert.equal(args.db.documents.get(path).submittedAt, 'server-time');
  await assert.rejects(saveFormResponse(args), AssessmentValidationError);
  await assert.rejects(saveFormResponse({ ...args, answers: { q1: ['a'] }, submit: true }),
    AssessmentValidationError);
});

test('permits a new submission for a newly published version', async () => {
  const args = fixture();
  await saveFormResponse({ ...args, answers: { q1: ['a'] }, submit: true });
  args.db.documents.set('forms/form1', { published: true, kind: 'assessment', version: 2 });
  args.db.documents.set('forms/form1/versions/2', {
    ...args.db.documents.get('forms/form1/versions/1'), number: 2,
  });
  await assert.rejects(saveFormResponse(args), AssessmentValidationError);
  await saveFormResponse({ ...args, versionNumber: 2, answers: { q1: ['b'] }, submit: true });
  assert.equal(args.db.documents.get('forms/form1/versions/2/responses/student1').score, 0);
  assert.equal(args.db.documents.get('forms/form1/versions/1/responses/student1').score, 2);
});

test('rejects unauthorized, out-of-window, archived and mismatched requests without writing', async () => {
  for (const setup of [
    (a) => { a.user.role = 'guidance'; },
    (a) => { a.db.documents.set('students/student1', { status: 'pending', yearLevel: 3 }); },
    (a) => { a.db.documents.set('students/student1', { status: 'verified', yearLevel: 4 }); },
    (a) => { a.now = () => 201; },
    (a) => { a.db.documents.set('forms/form1', { published: true, archived: true, kind: 'assessment', version: 1 }); },
    (a) => { a.db.documents.set('forms/form1', { published: true, kind: 'evaluation', version: 1 }); },
    (a) => { a.db.documents.get('forms/form1/versions/1').number = 2; },
    (a) => { a.answers = { q1: ['unknown'] }; },
  ]) {
    const args = fixture();
    setup(args);
    await assert.rejects(saveFormResponse(args), AssessmentValidationError);
    assert.equal(args.db.documents.has('forms/form1/versions/1/responses/student1'), false);
  }
});
