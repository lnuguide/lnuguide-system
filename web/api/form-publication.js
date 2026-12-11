'use strict';

const { admin, db } = require('./_lib');
const { createEvaluationPublicationHandler } = require('./_evaluation_publication_handler');

module.exports = createEvaluationPublicationHandler({
  auth: admin.auth(),
  db,
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
});
