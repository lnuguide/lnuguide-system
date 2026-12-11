'use strict';

const { AssessmentValidationError } = require('./_assessment_validation');

const choiceTypes = new Set(['multipleChoice', 'checkboxes', 'dropdown']);

function requireValue(condition, message) {
  if (!condition) throw new AssessmentValidationError(message);
}

function validId(id) {
  return typeof id === 'string' && /^[A-Za-z0-9_-]{1,100}$/.test(id);
}

// Turns a draft's sections and branching rules into the published shape.
// Questions are returned ordered by section; branches may only jump forward,
// so a student can never be sent in a loop. Drafts without sections publish
// exactly as before (no `sections` field).
function applySections(questions, rawSections) {
  if (rawSections === undefined || rawSections === null ||
      (Array.isArray(rawSections) && rawSections.length === 0)) {
    return { questions, sections: undefined };
  }
  requireValue(Array.isArray(rawSections) && rawSections.length <= 50, 'Sections are invalid.');
  const order = new Map();
  rawSections.forEach((section, index) => {
    requireValue(section && typeof section === 'object' && validId(section.id) &&
      !order.has(section.id), 'Section IDs are invalid or duplicated.');
    order.set(section.id, index);
  });
  const placed = questions.map((question) => {
    const sectionId = question.sectionId || rawSections[0].id;
    requireValue(order.has(sectionId), 'A question belongs to an unknown section.');
    return { ...question, sectionId };
  });
  const ordered = placed
    .map((question, index) => ({ question, index }))
    .sort((a, b) => order.get(a.question.sectionId) - order.get(b.question.sectionId) || a.index - b.index)
    .map(({ question }) => question);
  const sections = rawSections.map((section, index) => {
    const title = typeof section.title === 'string' ? section.title.trim() : '';
    const description = typeof section.description === 'string' ? section.description.trim() : '';
    requireValue(title.length <= 150 && description.length <= 4000, 'Section text is too long.');
    requireValue(ordered.some((q) => q.sectionId === section.id),
      `Section ${index + 1} needs at least one question.`);
    const rawBranches = section.branches === undefined ? [] : section.branches;
    requireValue(Array.isArray(rawBranches) && rawBranches.length <= 20, 'Branching rules are invalid.');
    const branches = rawBranches.map((branch) => {
      requireValue(branch && typeof branch === 'object', 'Branching rule is invalid.');
      const question = ordered.find((q) => q.key && q.key === branch.questionKey &&
        q.sectionId === section.id && choiceTypes.has(q.type));
      requireValue(question, 'A branching rule must use a choice question in the same section.');
      const choice = question.choices.find((c) => c.label === String(branch.choice).trim());
      requireValue(choice, 'A branching rule uses a choice that does not exist.');
      requireValue(branch.target === 'submit' ||
        (order.has(branch.target) && order.get(branch.target) > index),
      'A branching rule can only jump to a later section or to the end.');
      return { questionId: question.id, choiceId: choice.id, goTo: branch.target };
    });
    return { id: section.id, title, description, branches };
  });
  return { questions: ordered, sections };
}

module.exports = { applySections };
