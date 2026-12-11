'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { prepareVersion, publishForm } = require('../web/api/_form_publication');
const { AssessmentValidationError } = require('../web/api/_assessment_validation');

function draft() {
  return {
    title: 'Skills', description: '', instructions: 'Answer personally.',
    scoringEnabled: true, eligibleYears: [1, 3], startAt: 100, deadlineAt: 300,
    questions: [
      {
        id: 'q1', type: 'multipleChoice', prompt: 'Choose', required: true, points: 2,
        choices: [
          { id: 'a', label: 'Option A', isCorrect: true },
          { id: 'b', label: 'Option B', isCorrect: false },
        ],
      },
      { id: 'q2', type: 'paragraph', prompt: 'Explain', required: false },
    ],
  };
}

function fixture() {
  const docs = new Map([
    ['forms/f1', { kind: 'assessment', version: 0, published: false, draft: draft() }],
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
        update: (item, value) => writes.push([item.path, { ...docs.get(item.path), ...value }]),
      });
      for (const [path, value] of writes) docs.set(path, value);
      return result;
    },
  };
  return { docs, db, formId: 'f1', now: () => 200, serverTimestamp: () => 'timestamp' };
}

test('publication strips scoring keys and points from student-facing questions', () => {
  const result = prepareVersion(draft(), 'assessment', 1);
  assert.equal(result.privateVersion.questions[0].choices[0].isCorrect, true);
  assert.equal(result.privateVersion.questions[0].points, 2);
  assert.deepEqual(result.publicVersion.questions[0].choices, [
    { id: 'a', label: 'Option A' }, { id: 'b', label: 'Option B' },
  ]);
  assert.equal(JSON.stringify(result.publicVersion).includes('isCorrect'), false);
  assert.equal(JSON.stringify(result.publicVersion).includes('points'), false);
  assert.equal(result.publicVersion.questions[1].required, false);
});

test('rejects invalid publication configuration', () => {
  const mutations = [
    (d) => { d.title = ' '; },
    (d) => { d.eligibleYears = []; },
    (d) => { d.eligibleYears = [1, 1]; },
    (d) => { d.deadlineAt = d.startAt; },
    (d) => { d.questions[0].prompt = ''; },
    (d) => { d.questions[0].choices[1].label = 'Option A'; },
    (d) => { d.questions[0].choices[0].isCorrect = false; },
    (d) => { d.questions[0].choices[1].id = 'a'; },
  ];
  for (const mutate of mutations) {
    const data = draft();
    mutate(data);
    assert.throws(() => prepareVersion(data, 'assessment', 1), AssessmentValidationError);
  }
  assert.throws(() => prepareVersion(draft(), 'evaluation', 1), AssessmentValidationError);
  const evaluation = draft();
  evaluation.scoringEnabled = false;
  assert.equal(prepareVersion(evaluation, 'evaluation', 1).privateVersion.scoringEnabled, false);
});

test('publishes version and public catalogue atomically without overwriting prior versions', async () => {
  const args = fixture();
  assert.equal(await publishForm(args), 1);
  assert.equal(args.docs.get('forms/f1').version, 1);
  assert.equal(args.docs.get('forms/f1').published, true);
  assert.equal(args.docs.get('forms/f1/versions/1').questions[0].choices[0].isCorrect, true);
  assert.equal(args.docs.get('publishedForms/f1').questions[0].choices[0].isCorrect, undefined);
  args.docs.get('forms/f1').draft.title = 'Revised';
  assert.equal(await publishForm(args), 2);
  assert.equal(args.docs.get('forms/f1/versions/1').title, 'Skills');
  assert.equal(args.docs.get('forms/f1/versions/2').title, 'Revised');
  assert.equal(args.docs.get('publishedForms/f1').number, 2);
});

test('rejects expired, archived, missing and conflicting versions without writes', async () => {
  for (const mutate of [
    (f) => { f.now = () => 300; },
    (f) => { f.docs.get('forms/f1').archived = true; },
    (f) => { f.docs.delete('forms/f1'); },
    (f) => { f.docs.set('forms/f1/versions/1', { existing: true }); },
  ]) {
    const args = fixture();
    mutate(args);
    const before = structuredClone([...args.docs]);
    await assert.rejects(publishForm(args), AssessmentValidationError);
    assert.deepEqual([...args.docs], before);
  }
});

test('evaluation publication snapshots the linked teacher and validates assigned year', async () => {
  const args = fixture();
  const form = args.docs.get('forms/f1');
  form.kind = 'evaluation';
  form.draft.scoringEnabled = false;
  form.draft.eligibleYears = [3];
  form.draft.teacherId = 'teacher1';
  args.docs.set('teacherAssignments/teacher1', {
    teacherName: 'Instructor', teacherCode: 'T01', subjectName: 'Mathematics',
    subjectCode: 'M01', collegeDepartment: 'Sciences', program: 'BS Mathematics',
    assignedYearLevel: 3, archived: false,
  });
  await publishForm(args);
  const published = args.docs.get('publishedForms/f1');
  assert.equal(published.teacher.teacherName, 'Instructor');
  assert.equal(published.teacher.subjectCode, 'M01');
  assert.equal(published.teacher.id, 'teacher1');
  args.docs.get('teacherAssignments/teacher1').teacherName = 'New name';
  assert.equal(published.teacher.teacherName, 'Instructor');
  assert.equal(args.docs.get('forms/f1/versions/1').teacher.teacherName, 'Instructor');
});

test('evaluation publication rejects missing, archived or mismatched teacher assignments', async () => {
  for (const teacher of [
    null,
    {
      teacherName: 'Instructor', teacherCode: 'T01', subjectName: 'Mathematics',
      subjectCode: 'M01', collegeDepartment: 'Sciences', program: 'BS',
      assignedYearLevel: 3, archived: true,
    },
    {
      teacherName: 'Instructor', teacherCode: 'T01', subjectName: 'Mathematics',
      subjectCode: 'M01', collegeDepartment: 'Sciences', program: 'BS',
      assignedYearLevel: 2, archived: false,
    },
  ]) {
    const args = fixture();
    const form = args.docs.get('forms/f1');
    form.kind = 'evaluation';
    form.draft.scoringEnabled = false;
    form.draft.eligibleYears = [3];
    form.draft.teacherId = 'teacher1';
    if (teacher) args.docs.set('teacherAssignments/teacher1', teacher);
    await assert.rejects(publishForm(args), AssessmentValidationError);
    assert.equal(args.docs.has('publishedForms/f1'), false);
    assert.equal(args.docs.has('forms/f1/versions/1'), false);
  }
});

test('assessment publication snapshots a selected active category', async () => {
  const args = fixture();
  args.docs.get('forms/f1').draft.categoryId = 'c1';
  args.docs.set('assessmentCategories/c1', { name: 'Student-selected category', archived: false });
  await publishForm(args);
  assert.deepEqual(args.docs.get('publishedForms/f1').category, {
    id: 'c1', name: 'Student-selected category',
  });
  args.docs.get('assessmentCategories/c1').name = 'Renamed';
  assert.equal(args.docs.get('forms/f1/versions/1').category.name, 'Student-selected category');
});

test('assessment publication rejects missing and archived selected categories', async () => {
  for (const category of [null, { name: 'Category', archived: true }]) {
    const args = fixture();
    args.docs.get('forms/f1').draft.categoryId = 'c1';
    if (category) args.docs.set('assessmentCategories/c1', category);
    await assert.rejects(publishForm(args), AssessmentValidationError);
    assert.equal(args.docs.has('publishedForms/f1'), false);
  }
});
