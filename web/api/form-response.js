'use strict';

const { admin, db } = require('./_lib');
const { createFormResponseHandler } = require('./_form_response_handler');

module.exports = createFormResponseHandler({
  auth: admin.auth(),
  db,
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
});
