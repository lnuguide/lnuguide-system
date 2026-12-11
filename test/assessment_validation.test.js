'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  AssessmentValidationError,
  checkSubmissionEligibility,
  validateAnswers,
} = require('../web/api/_assessment_validation');

const version = () => ({
  scoringEnabled: true,
  questions: [
    {
      id: 'q1', type: 'multipleChoice', required: true, points: 2,
      choices: [{ id: 'a', isCorrect: true }, { id: 'b', isCorrect: false }],
    },
    {
      id: 'q2', type: 'checkboxes', required: true, points: 3,
      choices: [
        { id: 'a', isCorrect: true }, { id: 'b', isCorrect: true },
        { id: 'c', isCorrect: false },
      ],
    },
    { id: 'q3', type: 'linearScale', required: true, scaleMin: 1, scaleMax: 5 },
    { id: 'q4', type: 'paragraph', required: false },
  ],
});

test('only actual answers are counted and an unfinished draft has no fabricated progress', () => {
  assert.deepEqual(validateAnswers(version(), {}), {
    answeredCount: 0, questionCount: 4, effectiveAnswers: {}, score: null, maxScore: null,
  });
  assert.equal(validateAnswers(version(), { q3: 3 }).answeredCount, 1);
});

test('required answers must be present on submission', () => {
  assert.throws(() => validateAnswers(version(), {}, { requireComplete: true }),
    AssessmentValidationError);
});

test('score follows exact approved choice keys only', () => {
  const answers = { q1: ['a'], q2: ['b', 'a'], q3: 4 };
  assert.equal(validateAnswers(version(), answers, { requireComplete: true }).score, 5);
  answers.q2 = ['a', 'c'];
  assert.equal(validateAnswers(version(), answers, { requireComplete: true }).score, 2);
});

test('unscored forms never produce a score', () => {
  const v = version();
  v.scoringEnabled = false;
  assert.equal(validateAnswers(v, { q1: ['b'] }).score, null);
});

test('invalid or unknown responses are refused', () => {
  for (const answers of [
    { q1: ['a', 'b'] }, { q1: ['unknown'] }, { q2: ['a', 'a'] },
    { q3: 6 }, { q3: '3' }, { q4: '   ' }, { other: 'x' },
  ]) {
    assert.throws(() => validateAnswers(version(), answers), AssessmentValidationError);
  }
});

test('invalid scoring and duplicate question configuration is refused', () => {
  let v = version();
  v.questions[0].choices[0].isCorrect = false;
  assert.throws(() => validateAnswers(v, {}), AssessmentValidationError);
  v = version();
  v.questions[1].id = 'q1';
  assert.throws(() => validateAnswers(v, {}), AssessmentValidationError);
  v = version();
  v.questions[0].choices[1].isCorrect = true;
  assert.throws(() => validateAnswers(v, {}), AssessmentValidationError);
});

test('only verified, eligible students may submit the current open form', () => {
  const context = {
    user: { uid: 'student', role: 'student' },
    student: { status: 'verified', yearLevel: 5, college: 'Education' },
    form: { published: true, kind: 'evaluation', version: 2 },
    version: { number: 2, eligibleYears: [5], assignedDepartment: 'Education', startAt: 100, deadlineAt: 200 },
    now: 150,
  };
  assert.doesNotThrow(() => checkSubmissionEligibility(context));
  for (const change of [
    { user: { uid: 'g', role: 'guidance' } },
    { student: { status: 'pending', yearLevel: 5 } },
    { student: { status: 'verified', yearLevel: 4 } },
    { student: { status: 'verified', yearLevel: 5, college: 'Sciences' } },
    { version: { number: 2, eligibleYears: [5], startAt: 100, deadlineAt: 200 } },
    { form: { published: false, kind: 'evaluation', version: 2 } },
    { form: { published: true, kind: 'evaluation', version: 3 } },
    { now: 99 }, { now: 201 },
    { version: { number: 2, eligibleYears: [], startAt: 100, deadlineAt: 200 } },
    { version: { number: 2, eligibleYears: [5, 5], startAt: 100, deadlineAt: 200 } },
  ]) {
    assert.throws(() => checkSubmissionEligibility({ ...context, ...change }),
      AssessmentValidationError);
  }
  const assessment = {
    ...context,
    form: { published: true, kind: 'assessment', version: 2 },
  };
  assert.doesNotThrow(() => checkSubmissionEligibility(assessment));
  assert.throws(() => checkSubmissionEligibility({
    ...assessment, student: { status: 'verified', yearLevel: 4 },
  }), AssessmentValidationError);
  assert.throws(() => checkSubmissionEligibility({ ...assessment, now: 201 }),
    AssessmentValidationError);
});
