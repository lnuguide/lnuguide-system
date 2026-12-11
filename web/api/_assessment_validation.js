'use strict';

const { studentVerifiedAndActive } = require('./_student_account_access');

class AssessmentValidationError extends Error {
  constructor(message) {
    super(message);
    this.name = 'AssessmentValidationError';
  }
}

function requireCondition(condition, message) {
  if (!condition) throw new AssessmentValidationError(message);
}

function isObject(value) {
  return value !== null && typeof value === 'object' && !Array.isArray(value);
}

function validId(id) {
  return typeof id === 'string' && /^[A-Za-z0-9_-]{1,100}$/.test(id);
}

const choiceTypes = new Set(['multipleChoice', 'checkboxes', 'dropdown']);
const textTypes = new Set(['shortAnswer', 'paragraph']);
const types = new Set([...choiceTypes, ...textTypes, 'linearScale']);

// Sections are shown in order; a branching rule can skip ahead to a later
// section or finish. Returns null for forms that have no sections.
function visibleQuestionIds(version, answers) {
  if (!Array.isArray(version.sections) || version.sections.length === 0) return null;
  const position = new Map(version.sections.map((section, index) => [section.id, index]));
  const visible = new Set();
  let index = 0;
  while (index < version.sections.length) {
    const section = version.sections[index];
    for (const question of version.questions) {
      if (question.sectionId === section.id) visible.add(question.id);
    }
    let next = index + 1;
    for (const branch of Array.isArray(section.branches) ? section.branches : []) {
      const answer = Object.hasOwn(answers, branch.questionId) ? answers[branch.questionId] : undefined;
      if (Array.isArray(answer) && answer.includes(branch.choiceId)) {
        if (branch.goTo === 'submit') next = Infinity;
        else if (position.has(branch.goTo) && position.get(branch.goTo) > index) next = position.get(branch.goTo);
        break;
      }
    }
    index = next;
  }
  return visible;
}

// This validates a trusted, published version as well as student input. It
// must run on the server: scoring keys must never be trusted from a client.
function validateAnswers(version, answers, { requireComplete = false } = {}) {
  requireCondition(isObject(version), 'Assessment version is invalid.');
  requireCondition(
    Array.isArray(version.questions) &&
      version.questions.length > 0 &&
      version.questions.length <= 100,
    'Assessment questions are invalid.',
  );
  requireCondition(
    typeof version.scoringEnabled === 'boolean',
    'Assessment scoring configuration is invalid.',
  );
  requireCondition(isObject(answers), 'Answers must be an object.');
  const questionIds = new Set();
  let score = 0;
  let maxScore = 0;
  let answeredCount = 0;
  const visible = requireComplete ? visibleQuestionIds(version, answers) : null;

  for (const question of version.questions) {
    requireCondition(isObject(question) && validId(question.id), 'Question ID is invalid.');
    requireCondition(!questionIds.has(question.id), 'Question IDs must be unique.');
    questionIds.add(question.id);
    requireCondition(types.has(question.type), 'Question type is invalid.');
    requireCondition(typeof question.required === 'boolean', 'Question requirement is invalid.');

    let correct = [];
    if (choiceTypes.has(question.type)) {
      requireCondition(
        Array.isArray(question.choices) &&
          question.choices.length >= 2 &&
          question.choices.length <= 100,
        'Question choices are invalid.',
      );
      const ids = new Set();
      for (const choice of question.choices) {
        requireCondition(
          isObject(choice) && validId(choice.id) &&
            typeof choice.isCorrect === 'boolean' && !ids.has(choice.id),
          'Question choice configuration is invalid.',
        );
        ids.add(choice.id);
        if (choice.isCorrect) correct.push(choice.id);
      }
      if (version.scoringEnabled) {
        requireCondition(
          Number.isSafeInteger(question.points) && question.points >= 0 &&
            question.points <= 1000,
          'Question points are invalid.',
        );
        requireCondition(
          question.points === 0 || correct.length > 0,
          'A scored question requires a correct answer.',
        );
        requireCondition(
          question.type === 'checkboxes' || correct.length <= 1,
          'Single-choice questions cannot have multiple correct answers.',
        );
        if (question.points > 0) maxScore += question.points;
      }
    } else if (question.type === 'linearScale') {
      requireCondition(
        Number.isSafeInteger(question.scaleMin) &&
          Number.isSafeInteger(question.scaleMax) &&
          question.scaleMin < question.scaleMax &&
          question.scaleMax - question.scaleMin <= 100,
        'Question scale is invalid.',
      );
    }

    const answer = Object.hasOwn(answers, question.id) ? answers[question.id] : undefined;
    if (answer === undefined || answer === null) {
      requireCondition(
        !requireComplete || !question.required || (visible !== null && !visible.has(question.id)),
        'A required question is unanswered.',
      );
      continue;
    }
    if (choiceTypes.has(question.type)) {
      requireCondition(
        Array.isArray(answer) && answer.length > 0 &&
          answer.every(validId) && new Set(answer).size === answer.length &&
          (question.type === 'checkboxes' || answer.length === 1),
        'Choice answer is invalid.',
      );
      const allowed = new Set(question.choices.map((choice) => choice.id));
      requireCondition(answer.every((id) => allowed.has(id)), 'Answer contains an unknown choice.');
      if (version.scoringEnabled && question.points > 0 &&
          answer.length === correct.length && answer.every((id) => correct.includes(id))) {
        score += question.points;
      }
    } else if (textTypes.has(question.type)) {
      requireCondition(
        typeof answer === 'string' && answer.trim().length > 0 && answer.length <= 5000,
        'Text answer is invalid.',
      );
    } else {
      requireCondition(
        Number.isSafeInteger(answer) &&
          answer >= question.scaleMin && answer <= question.scaleMax,
        'Scale answer is invalid.',
      );
    }
    if (visible === null || visible.has(question.id)) answeredCount++;
  }

  requireCondition(
    Object.keys(answers).every((id) => questionIds.has(id)),
    'Answers contain an unknown question.',
  );
  const effectiveAnswers = visible === null
    ? answers
    : Object.fromEntries(Object.entries(answers).filter(([id]) => visible.has(id)));
  return {
    answeredCount,
    questionCount: visible === null ? version.questions.length : visible.size,
    effectiveAnswers,
    score: requireComplete && version.scoringEnabled && maxScore > 0 ? score : null,
    maxScore: requireComplete && version.scoringEnabled && maxScore > 0 ? maxScore : null,
  };
}

// Callers must obtain the user from a verified ID token and load the student's
// profile by that UID; none of these arguments may come from the request body.
function checkSubmissionEligibility({ user, student, form, version, now }) {
  requireCondition(
    isObject(user) && typeof user.uid === 'string' &&
      user.uid.length > 0 && user.role === 'student',
    'Only students can submit responses.',
  );
  requireCondition(
    isObject(student) && studentVerifiedAndActive(student) &&
      Number.isInteger(student.yearLevel) && student.yearLevel >= 1 &&
      student.yearLevel <= 5,
    'A verified student profile is required.',
  );
  requireCondition(
    isObject(form) && form.published === true &&
      (form.kind === 'assessment' || form.kind === 'evaluation') &&
      Number.isSafeInteger(form.version) && form.version > 0,
    'This form is not available.',
  );
  requireCondition(
    isObject(version) && version.number === form.version,
    'This form has changed. Reload it before submitting.',
  );
  requireCondition(Number.isSafeInteger(now), 'Server time is invalid.');
  requireCondition(
    Array.isArray(version.eligibleYears) &&
      version.eligibleYears.length > 0 &&
      version.eligibleYears.every((year) => Number.isInteger(year) && year >= 1 && year <= 5) &&
      new Set(version.eligibleYears).size === version.eligibleYears.length &&
      Number.isSafeInteger(version.startAt) &&
      Number.isSafeInteger(version.deadlineAt) &&
      version.startAt < version.deadlineAt,
    'Form assignment is invalid.',
  );
  requireCondition(
    version.eligibleYears.includes(student.yearLevel),
    'This form is not assigned to your year level.',
  );
  if (form.kind === 'evaluation') {
    requireCondition(
      typeof version.assignedDepartment === 'string' &&
        version.assignedDepartment.length > 0 &&
        typeof student.college === 'string' &&
        student.college === version.assignedDepartment,
      'This evaluation is not assigned to your department.',
    );
  }
  requireCondition(
    now >= version.startAt && now < version.deadlineAt,
    'This form is not open.',
  );
}

module.exports = {
  AssessmentValidationError,
  checkSubmissionEligibility,
  validateAnswers,
  visibleQuestionIds,
};
