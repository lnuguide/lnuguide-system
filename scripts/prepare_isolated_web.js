'use strict';

const fs = require('node:fs');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { readIsolatedApiKey, readProductionIdentifiers, verifyIsolatedOutput } =
  require('./isolated_web/build_validation');

const root = path.resolve(__dirname, '..');
const project = 'lnuguide-invite-test-ad16f2';
const appId = '1:507296052463:web:1a206d97f5d9a9bb3c971a';

function run(command, args, capture = false) {
  const result = spawnSync(command, args, {
    cwd: root, encoding: 'utf8', stdio: capture ? 'pipe' : 'inherit',
    windowsVerbatimArguments: true,
  });
  if (result.error) throw result.error;
  if (result.status !== 0) throw new Error(`Command failed: ${path.basename(command)}`);
  return result.stdout;
}

function runWindowsCommand(executable, args, capture = false) {
  if (!process.env.ComSpec || [executable, ...args].some((arg) => /["\r\n%]/.test(arg))) {
    throw new Error('Unsupported executable or argument.');
  }
  const command = [executable, ...args].map((arg) => `"${arg}"`).join(' ');
  return run(process.env.ComSpec, ['/d', '/s', '/c', `"${command}"`], capture);
}

function main() {
  if (process.platform !== 'win32' || process.argv.length !== 5) {
    throw new Error('Usage: node scripts\\prepare_isolated_web.js <new-output-path> <flutter.bat> <firebase.cmd>');
  }
  const output = path.resolve(process.argv[2]);
  const relative = path.relative(root, output);
  if (fs.existsSync(output) || !relative || (!relative.startsWith('..' + path.sep) && !path.isAbsolute(relative))) {
    throw new Error('Choose a new output directory outside the LNUGuide workspace.');
  }
  if (!fs.statSync(path.dirname(output)).isDirectory()) throw new Error('Output parent must exist.');
  const firebase = path.resolve(process.argv[4]);
  const flutter = path.resolve(process.argv[3]);
  const result = JSON.parse(runWindowsCommand(firebase,
    ['apps:sdkconfig', 'WEB', appId, '--project', project, '--json'], true));
  const config = result.result && result.result.sdkConfig;
  const pinnedApiKey = readIsolatedApiKey(fs.readFileSync(
    path.join(root, 'lib', 'core', 'live', 'environment_configuration.dart'), 'utf8'));
  const production = readProductionIdentifiers(fs.readFileSync(
    path.join(root, 'lib', 'firebase_options.dart'), 'utf8'));
  if (!config || config.projectId !== project || config.appId !== appId ||
      config.messagingSenderId !== '507296052463' ||
      config.authDomain !== `${project}.firebaseapp.com` ||
      typeof config.apiKey !== 'string' || !/^[A-Za-z0-9_-]+$/.test(config.apiKey) ||
      config.apiKey !== pinnedApiKey || production.apiKey.includes(config.apiKey)) {
    throw new Error('Firebase returned unexpected isolated web configuration.');
  }

  runWindowsCommand(flutter, ['build', 'web', '--no-pub', '--output', output,
    '--dart-define=LNUGUIDE_ISOLATED=true', `--dart-define=LNUGUIDE_ISOLATED_API_KEY=${config.apiKey}`]);
  const api = path.join(output, 'api');
  fs.renameSync(path.join(api, '_lib.js'), path.join(api, '_lib_base.js'));
  for (const name of ['_lib.js', '_isolation.js']) {
    fs.copyFileSync(path.join(__dirname, 'isolated_web', name), path.join(api, name));
  }
  const disabled = ['otp-request.js', 'otp-verify.js', 'health.js'];
  for (const name of disabled) {
    fs.copyFileSync(path.join(__dirname, 'isolated_web', 'disabled_endpoint.js'), path.join(api, name));
  }
  const apk = path.join(output, 'downloads', 'LNUGuide.apk');
  if (fs.existsSync(apk)) fs.unlinkSync(apk);
  for (const name of fs.readdirSync(api).filter((entry) => entry.endsWith('.js'))) {
    const text = fs.readFileSync(path.join(api, name), 'utf8');
    if (text.includes('api.brevo.com')) throw new Error('Outbound email code remains in the isolated API bundle.');
    if (!name.startsWith('_') && !disabled.includes(name) &&
        !/require\(['"]\.\/_lib['"]\)/.test(text)) {
      throw new Error(`API entry point ${name} does not use the isolated Firebase guard.`);
    }
  }
  const js = fs.readFileSync(path.join(output, 'main.dart.js'), 'utf8');
  if (![project, appId, config.apiKey].every((value) => js.includes(value))) {
    throw new Error('Built web application is missing the isolated Firebase configuration.');
  }
  verifyIsolatedOutput(output, production);
  console.log(`Prepared isolated web bundle at ${output}. No deployment was performed.`);
}

try {
  main();
} catch (error) {
  console.error('Isolated web preparation failed:', error.message);
  process.exitCode = 1;
}
