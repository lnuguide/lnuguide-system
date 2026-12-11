'use strict';

const admin = require('firebase-admin');
const { initializeIsolatedAdmin } = require('./_isolation');

initializeIsolatedAdmin(admin, process.env);
module.exports = require('./_lib_base');
