'use strict';

const { admin, db } = require('./_lib');
const { createGuidanceDirectoryHandler } = require('./_guidance_directory_handler');

module.exports = createGuidanceDirectoryHandler({ auth: admin.auth(), db });
