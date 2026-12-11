'use strict';

const { spawnSync } = require('node:child_process');

const tests = [
  'guidance_active_access_rules.test.js',
  'direct_message_rules.test.js',
  'evaluation_draft_rules.test.js',
  'assessment_draft_rules.test.js',
  'guidance_catalog_rules.test.js',
  'teacher_directory_rules.test.js',
  'announcement_archive_rules.test.js',
  'emergency_categories_rules.test.js',
  'notification_preferences_rules.test.js',
  'firestore_onboarding_rules.test.js',
  'student_account_access_rules.test.js',
  'student_restriction_emulator.test.js',
];
for (const test of tests) {
  console.log(`Running ${test}`);
  const result = spawnSync(process.execPath, [`test\\${test}`, 'firestore.rules'], { stdio: 'inherit' });
  if (result.error) throw result.error;
  if (result.status !== 0) process.exit(result.status || 1);
}
