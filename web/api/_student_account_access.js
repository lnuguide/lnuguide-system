'use strict';

// Missing accountStatus identifies legacy records; explicit unknown values
// must never grant access.
function studentAccountAllowed(student) {
  if (!student || typeof student !== 'object' || Array.isArray(student)) return false;
  if (!Object.prototype.hasOwnProperty.call(student, 'accountStatus')) return true;
  return student.accountStatus === 'pending' || student.accountStatus === 'active';
}

function studentVerifiedAndActive(student) {
  return studentAccountAllowed(student) && student.status === 'verified' &&
    (!Object.prototype.hasOwnProperty.call(student, 'accountStatus') ||
      student.accountStatus === 'active');
}

module.exports = { studentAccountAllowed, studentVerifiedAndActive };
