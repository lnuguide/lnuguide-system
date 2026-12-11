'use strict';

const { AssessmentValidationError } = require('./_assessment_validation');

const textFields = [
  'teacherName', 'teacherCode', 'subjectName', 'subjectCode',
  'collegeDepartment', 'program',
];

function teacherSnapshot(id, data) {
  if (typeof id !== 'string' || !/^[A-Za-z0-9_-]{1,100}$/.test(id) ||
      !data || typeof data !== 'object' ||
      !Number.isInteger(data.assignedYearLevel) ||
      data.assignedYearLevel < 1 || data.assignedYearLevel > 5 ||
      data.archived !== false) {
    throw new AssessmentValidationError('Select an active teacher assignment.');
  }
  const result = { id };
  for (const field of textFields) {
    const value = data[field];
    if (typeof value !== 'string' || value.trim().length === 0 || value.length > 150) {
      throw new AssessmentValidationError('The selected teacher assignment is invalid.');
    }
    result[field] = value.trim();
  }
  result.assignedYearLevel = data.assignedYearLevel;
  return result;
}

module.exports = { teacherSnapshot };
