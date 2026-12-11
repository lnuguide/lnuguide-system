'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { changeFormState, permanentlyDeleteForm } = require('../web/api/_form_lifecycle');
const { AssessmentValidationError } = require('../web/api/_assessment_validation');
const { createEvaluationPublicationHandler } = require('../web/api/_evaluation_publication_handler');

function fixture(kind = 'assessment') {
  const prefix = kind === 'assessment' ? 'a' : 'e';
  const collection = kind === 'assessment' ? 'assessmentDrafts' : 'evaluationDrafts';
  const id = `${prefix}_one`;
  const docs = new Map([
    [`${collection}/one`, { title: 'Form', archived: false }],
    [`forms/${id}`, { kind, draftId: 'one', version: 2, published: true }],
    [`publishedForms/${id}`, { number: 2, published: true }],
    [`forms/${id}/versions/1/responses/student`, { status: 'submitted', answers: { q: 'one' } }],
    [`forms/${id}/versions/2/responses/student`, { status: 'submitted', answers: { q: 'two' } }],
  ]);
  const ref = (path) => ({ path, delete: async () => { docs.delete(path); } });
  const db = {
    collection: (name) => ({ doc: (value) => ref(`${name}/${value}`) }),
    runTransaction: async (run) => {
      const updates = [];
      const result = await run({
        get: async (item) => ({ exists: docs.has(item.path), data: () => docs.get(item.path) }),
        update: (item, value) => updates.push([item.path, value]),
      });
      for (const [path, value] of updates) docs.set(path, { ...docs.get(path), ...value });
      return result;
    },
    recursiveDelete: async (target) => {
      for (const path of docs.keys()) {
        if (path === target.path || path.startsWith(`${target.path}/`)) docs.delete(path);
      }
    },
  };
  return { db, docs, kind, draftId: 'one', expectedVersion: 2,
    serverTimestamp: () => 'timestamp', id, collection };
}

test('trash restore returns the published status and preserves assignments and responses', async () => {
  const f = fixture();
  await changeFormState({ ...f, action: 'delete' });
  assert.equal(f.docs.get(`publishedForms/${f.id}`).published, false);
  await changeFormState({ ...f, action: 'restore' });
  assert.equal(f.docs.get(`publishedForms/${f.id}`).published, true);
  assert.equal(f.docs.get(`forms/${f.id}`).published, true);
  assert.equal(f.docs.get(`${f.collection}/one`).deleted, false);
  assert.equal(f.docs.get(`forms/${f.id}/versions/1/responses/student`).answers.q, 'one');
});

test('trash restore preserves an archived form and legacy trash restores as a draft', async () => {
  const f = fixture();
  await changeFormState({ ...f, action: 'archive' });
  await changeFormState({ ...f, action: 'delete' });
  await changeFormState({ ...f, action: 'restore' });
  assert.equal(f.docs.get(`${f.collection}/one`).archived, true);
  assert.equal(f.docs.get(`forms/${f.id}`).published, false);
  f.docs.get(`${f.collection}/one`).deleted = true;
  delete f.docs.get(`${f.collection}/one`).trashPrevious;
  await changeFormState({ ...f, action: 'restore' });
  assert.equal(f.docs.get(`${f.collection}/one`).archived, false);
  assert.equal(f.docs.get(`forms/${f.id}`).status, 'draft');
});

test('permanent deletion requires trash and deletes only the selected form and all descendants', async () => {
  const f = fixture();
  f.docs.set('forms/a_other', { kind: 'assessment' });
  await assert.rejects(permanentlyDeleteForm(f), AssessmentValidationError);
  await changeFormState({ ...f, action: 'delete' });
  await permanentlyDeleteForm(f);
  assert.equal(f.docs.has(`${f.collection}/one`), false);
  assert.equal(f.docs.has(`publishedForms/${f.id}`), false);
  assert.equal([...f.docs.keys()].some((path) => path.startsWith(`forms/${f.id}`)), false);
  assert.equal(f.docs.has('forms/a_other'), true);
});

test('failed permanent deletion leaves a retryable locked tombstone', async () => {
  const f = fixture('evaluation');
  await changeFormState({ ...f, action: 'delete' });
  const original = f.db.recursiveDelete;
  f.db.recursiveDelete = async () => { throw new Error('offline'); };
  await assert.rejects(permanentlyDeleteForm(f), /offline/);
  assert.equal(f.docs.get(`${f.collection}/one`).deleting, true);
  await assert.rejects(changeFormState({ ...f, action: 'restore' }), AssessmentValidationError);
  f.db.recursiveDelete = original;
  await permanentlyDeleteForm(f);
  assert.equal(f.docs.has(`${f.collection}/one`), false);
});

for (const kind of ['assessment', 'evaluation']) {
  test(`${kind} unpublish, archive, delete, and recovery preserve every response`, async () => {
    const f = fixture(kind);
    const responses = [...f.docs].filter(([path]) => path.includes('/responses/'));
    await changeFormState({ ...f, action: 'unpublish' });
    assert.equal(f.docs.get(`forms/${f.id}`).published, false);
    assert.equal(f.docs.get(`forms/${f.id}`).status, 'unpublished');
    assert.equal(f.docs.get(`publishedForms/${f.id}`).published, false);
    await changeFormState({ ...f, action: 'archive' });
    assert.equal(f.docs.get(`${f.collection}/one`).archived, true);
    await changeFormState({ ...f, action: 'delete' });
    assert.equal(f.docs.get(`${f.collection}/one`).deleted, true);
    await changeFormState({ ...f, action: 'draft' });
    assert.equal(f.docs.get(`${f.collection}/one`).deleted, false);
    assert.equal(f.docs.get(`${f.collection}/one`).archived, false);
    assert.equal(f.docs.get(`forms/${f.id}`).status, 'draft');
    assert.deepEqual([...f.docs].filter(([path]) => path.includes('/responses/')), responses);
  });
}

test('rejects stale, invalid, missing, and inconsistent transitions without writes', async () => {
  for (const change of [
    (f) => { f.expectedVersion = 1; },
    (f) => { f.action = 'destroy'; },
    (f) => { f.docs.delete(`${f.collection}/one`); },
    (f) => { f.docs.delete(`publishedForms/${f.id}`); },
    (f) => { f.docs.get(`${f.collection}/one`).deleted = true; },
  ]) {
    const f = { ...fixture(), action: 'archive' };
    change(f);
    const before = structuredClone([...f.docs]);
    await assert.rejects(changeFormState(f), AssessmentValidationError);
    assert.deepEqual([...f.docs], before);
  }
});

test('students cannot invoke lifecycle endpoint', async () => {
  const f = fixture();
  const handler = createEvaluationPublicationHandler({
    db: f.db, serverTimestamp: f.serverTimestamp,
    auth: { verifyIdToken: async () => ({ uid: 'student', role: 'student' }) },
  });
  const res = { setHeader() {}, status(code) { this.code = code; return this; },
    json(body) { this.body = body; return this; }, end() { return this; } };
  await handler({ method: 'POST', headers: { authorization: 'Bearer token' },
    body: { kind: f.kind, draftId: 'one', expectedVersion: 2, action: 'delete' } }, res);
  assert.equal(res.code, 403);
  assert.equal(f.docs.get(`${f.collection}/one`).deleted, undefined);
});
