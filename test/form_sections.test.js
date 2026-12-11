'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { applySections } = require('../web/api/_form_sections');
const { prepareDraftQuestions } = require('../web/api/_evaluation_publication');
const { prepareVersion } = require('../web/api/_form_publication');
const { validateAnswers } = require('../web/api/_assessment_validation');

const draftQuestions = [
  { prompt: 'Ready?', type: 'multipleChoice', required: true, choices: 'Yes\nNo', key: 'k1', sectionId: 's1' },
  { prompt: 'Why not?', type: 'paragraph', required: true, choices: '', key: 'k2', sectionId: 's2' },
  { prompt: 'Final', type: 'shortAnswer', required: true, choices: '', key: 'k3', sectionId: 's3' },
];
const sections = [
  { id: 's1', title: 'Start', description: '', branches: [{ questionKey: 'k1', choice: 'Yes', target: 's3' }] },
  { id: 's2', title: 'Reason', description: '', branches: [] },
  { id: 's3', title: 'End', description: '', branches: [] },
];

function build(rawSections = sections) {
  const prepared = applySections(prepareDraftQuestions(draftQuestions), rawSections);
  return prepareVersion({
    title: 'T', description: '', instructions: '', scoringEnabled: false,
    eligibleYears: [1], startAt: 1, deadlineAt: 2,
    questions: prepared.questions, sections: prepared.sections,
  }, 'assessment', 1).privateVersion;
}

test('sections publish with question ids and branch targets', () => {
  const version = build();
  assert.equal(version.sections.length, 3);
  assert.deepEqual(version.sections[0].branches, [{ questionId: 'q1', choiceId: 'c1', goTo: 's3' }]);
  assert.equal(version.questions[1].sectionId, 's2');
});

test('required questions in skipped sections are not required', () => {
  const version = build();
  const result = validateAnswers(version, { q1: ['c1'], q3: 'done' }, { requireComplete: true });
  assert.equal(result.questionCount, 2);
  assert.equal(result.answeredCount, 2);
});

test('the other branch requires the reason section and drops hidden answers', () => {
  const version = build();
  assert.throws(() => validateAnswers(version, { q1: ['c2'], q3: 'x' }, { requireComplete: true }));
  const result = validateAnswers(version, { q1: ['c1'], q2: 'stale', q3: 'x' }, { requireComplete: true });
  assert.deepEqual(Object.keys(result.effectiveAnswers).sort(), ['q1', 'q3']);
});

test('forms without sections still require every required question', () => {
  const prepared = applySections(prepareDraftQuestions(draftQuestions), undefined);
  assert.equal(prepared.sections, undefined);
});

test('backward and unknown branch targets are rejected', () => {
  const bad = structuredClone(sections);
  bad[2].branches = [{ questionKey: 'k3', choice: 'x', target: 's1' }];
  assert.throws(() => build(bad));
  const backward = structuredClone(sections);
  backward[0].branches = [{ questionKey: 'k1', choice: 'Yes', target: 's1' }];
  assert.throws(() => build(backward));
});

test('empty sections cannot be published', () => {
  const extra = [...sections, { id: 's4', title: 'Empty', description: '', branches: [] }];
  assert.throws(() => build(extra));
});
