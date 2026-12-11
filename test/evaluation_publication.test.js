'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { AssessmentValidationError } = require('../web/api/_assessment_validation');
const { evaluationVersion, publishEvaluation } = require('../web/api/_evaluation_publication');

function draft() {
  return {
    title: 'Course review', instructor: 'Teacher', teacherCode: 'T01',
    subject: 'Mathematics', subjectCode: 'M01', department: 'Sciences', assignedDepartment: 'Education',
    questions: '', archived: false, eligibleYears: [1, 3],
    structuredQuestions: [
      { prompt: 'Rate teaching', type: 'linearScale', required: true, choices: '' },
      { prompt: 'Choose', type: 'multipleChoice', required: false, choices: 'Yes\nNo' },
    ],
  };
}

function fixture() {
  const docs = new Map([
    ['evaluationDrafts/a', draft()],
    ['teacherDirectory/T01', { code: 'T01', name: 'Teacher', department: 'Sciences',
      subjects: { M01: 'Mathematics' }, deleted: false }],
  ]);
  const ref = (path) => ({
    path, collection: (name) => ({ doc: (id) => ref(`${path}/${name}/${id}`) }),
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
  return { docs, db, draftId: 'a', expectedVersion: 0,
    startAt: 100, deadlineAt: 300, now: () => 200, serverTimestamp: () => 'timestamp' };
}

test('prepares direct teacher details and validates legacy ratings', () => {
  const data = draft();
  const versions = evaluationVersion(data, 100, 300, 1);
  assert.equal(versions.publicVersion.teacher.teacherName, 'Teacher');
  assert.equal(versions.publicVersion.assignedDepartment, 'Education');
  assert.equal(versions.privateVersion.assignedDepartment, 'Education');
  assert.deepEqual(versions.publicVersion.eligibleYears, [1, 3]);
  assert.deepEqual(versions.publicVersion.questions[0],
    { id: 'q1', prompt: 'Rate teaching', type: 'linearScale', required: true, scaleMin: 1, scaleMax: 5 });
  assert.equal(JSON.stringify(versions.publicVersion).includes('isCorrect'), false);
  delete data.structuredQuestions;
  data.questions = 'First\nSecond';
  assert.equal(evaluationVersion(data, 100, 300, 1).publicVersion.questions.length, 2);
});

test('invalid teacher, questions, years and dates are rejected', () => {
  for (const mutate of [
    (d) => { d.teacherCode = ' '; },
    (d) => { delete d.assignedDepartment; },
    (d) => { d.assignedDepartment = ' Education '; },
    (d) => { d.eligibleYears = [1, 1]; },
    (d) => { d.structuredQuestions = []; },
    (d) => { d.structuredQuestions[1].choices = 'Same\nSame'; },
    (d) => { d.structuredQuestions[1].type = 'unknown'; },
  ]) {
    const data = draft();
    mutate(data);
    assert.throws(() => evaluationVersion(data, 100, 300, 1), AssessmentValidationError);
  }
  assert.throws(() => evaluationVersion(draft(), 300, 100, 1), AssessmentValidationError);
});

test('publishes atomically, preserves versions, and rejects stale publication requests', async () => {
  const args = fixture();
  assert.deepEqual(await publishEvaluation(args), { formId: 'e_a', version: 1 });
  assert.equal(args.docs.get('publishedForms/e_a').number, 1);
  assert.equal(args.docs.get('forms/e_a/versions/1').teacher.subjectCode, 'M01');
  args.docs.get('evaluationDrafts/a').instructor = 'Revised teacher';
  await assert.rejects(publishEvaluation(args), AssessmentValidationError);
  assert.equal(args.docs.get('publishedForms/e_a').teacher.teacherName, 'Teacher');
  args.docs.get('teacherDirectory/T01').name = 'Revised teacher';
  args.expectedVersion = 1;
  assert.equal((await publishEvaluation(args)).version, 2);
  assert.equal(args.docs.get('forms/e_a/versions/1').teacher.teacherName, 'Teacher');
  assert.equal(args.docs.get('publishedForms/e_a').teacher.teacherName, 'Revised teacher');
});

test('rejects archived, missing, expired and conflicting records without writes', async () => {
  for (const mutate of [
    (f) => { f.docs.get('evaluationDrafts/a').archived = true; },
    (f) => { f.docs.delete('evaluationDrafts/a'); },
    (f) => { f.now = () => 300; },
    (f) => { f.docs.set('forms/e_a/versions/1', { existing: true }); },
    (f) => { f.docs.set('forms/e_a', { kind: 'assessment', version: 0 }); },
    (f) => { f.eligibleYears = [1]; },
  ]) {
    const args = fixture();
    mutate(args);
    const before = structuredClone([...args.docs]);
    await assert.rejects(publishEvaluation(args), AssessmentValidationError);
    assert.deepEqual([...args.docs], before);
  }
});

test('prevents reassignment of published evaluations to another teacher or subject', async () => {
  const args = fixture();
  await publishEvaluation(args);
  args.expectedVersion = 1;
  for (const [field, value] of [['teacherCode', 'T02'], ['subjectCode', 'M02']]) {
    const item = args.docs.get('evaluationDrafts/a');
    const original = item[field];
    item[field] = value;
    await assert.rejects(publishEvaluation(args));
    assert.equal(args.docs.get('forms/e_a').version, 1);
    item[field] = original;
  }
  assert.equal((await publishEvaluation(args)).version, 2);
});
