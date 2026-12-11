'use strict';

const fs = require('node:fs');
const path = require('node:path');

function readProductionIdentifiers(source) {
  const fields = ['projectId', 'authDomain', 'appId', 'apiKey', 'storageBucket', 'messagingSenderId'];
  const values = {};
  for (const field of fields) {
    const matches = [...source.matchAll(new RegExp(`\\b${field}:\\s*'([^']+)'`, 'g'))];
    if (!matches.length) throw new Error(`Missing production Firebase ${field}.`);
    values[field] = [...new Set(matches.map((match) => match[1]))];
  }
  if (values.projectId.length !== 1) throw new Error('Ambiguous production Firebase project ID.');
  return values;
}

function readIsolatedApiKey(source) {
  const matches = [...source.matchAll(/\bisolatedWebApiKey\s*=\s*'([^']+)'/g)];
  if (matches.length !== 1) throw new Error('Missing or ambiguous isolated web API key.');
  return matches[0][1];
}

function verifyNoProductionIdentifiers(content, production) {
  for (const [field, values] of Object.entries(production)) {
    for (const value of values) {
      if (field === 'projectId') {
        if (content.includes(`'${value}'`) || content.includes(`"${value}"`)) {
          throw new Error('Production Firebase project ID found in isolated output.');
        }
      } else if (content.includes(value)) {
        throw new Error(`Production Firebase ${field} found in isolated output.`);
      }
    }
  }
}

function verifyIsolatedOutput(directory, production) {
  for (const entry of fs.readdirSync(directory, { withFileTypes: true })) {
    const filename = path.join(directory, entry.name);
    if (entry.isDirectory()) {
      verifyIsolatedOutput(filename, production);
    } else if (entry.isFile()) {
      verifyNoProductionIdentifiers(fs.readFileSync(filename), production);
    } else {
      throw new Error('Unexpected non-file entry in isolated output.');
    }
  }
}

module.exports = {
  readIsolatedApiKey,
  readProductionIdentifiers,
  verifyIsolatedOutput,
  verifyNoProductionIdentifiers,
};
