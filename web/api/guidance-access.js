'use strict';

const { admin, db } = require('./_lib');
const { createGuidanceAccessHandler } = require('./_guidance_access_handler');

module.exports = createGuidanceAccessHandler({ auth: admin.auth(), db });
