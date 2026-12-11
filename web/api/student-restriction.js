'use strict';

const { admin, db } = require('./_lib');
const { createStudentRestrictionHandler } = require('./_student_restriction_handler');

module.exports = createStudentRestrictionHandler({
  auth: admin.auth(), db,
  timestamp: () => admin.firestore.FieldValue.serverTimestamp(),
});
