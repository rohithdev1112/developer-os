#!/usr/bin/env node
/**
 * Enterprise Developer OS -- Conventional Commit Validator
 *
 * Pure Node.js (20+/22+) zero-dependency validator for commit messages.
 * Loads rules from ../configs/commitlint.enterprise.json when present
 * (falling back to repository Conventional Commits defaults).
 *
 * Usage:
 *   node ./automation/scripts/check-commit.mjs --message "feat(ci): add label sync"
 *   node ./automation/scripts/check-commit.mjs .git/COMMIT_EDITMSG
 *   node ./automation/scripts/check-commit.mjs --file ./commit.txt --json
 */

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const SCRIPT_DIR = path.dirname(fileURLToPath(import.meta.url));
const DEFAULT_CONFIG_PATH = path.resolve(SCRIPT_DIR, '..', 'configs', 'commitlint.enterprise.json');

const DEFAULT_TYPES = [
  'feat',
  'fix',
  'docs',
  'style',
  'refactor',
  'perf',
  'test',
  'build',
  'ci',
  'chore',
  'revert',
  'security',
];

const HEADER_RE = /^([a-z][a-z0-9-]*)(?:\(([a-z0-9][a-z0-9._/-]*)\))?(!)?:\s+(.+)$/;
const IGNORED_PREFIXES = ['Merge ', 'Revert "', 'fixup! ', 'squash! ', 'amend! '];

function printHelp() {
  const lines = [
    'Usage: node ./automation/scripts/check-commit.mjs [commit-msg-file] [options]',
    '',
    'Options:',
    '  -m, --message <msg>  Validate an inline commit message string',
    '  --file <path>        Read commit message from a file path',
    '  --config <path>      Path to JSON config (default: ../configs/commitlint.enterprise.json)',
    '  --json               Output structured JSON result',
    '  -h, --help           Show this help text',
  ];
  process.stdout.write(`${lines.join('\n')}\n`);
}

function parseArgs(argv) {
  const options = {
    message: null,
    file: null,
    config: DEFAULT_CONFIG_PATH,
    json: false,
    help: false,
  };

  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === '-h' || arg === '--help') {
      options.help = true;
      return options;
    }
    if (arg === '--json') {
      options.json = true;
      continue;
    }
    if (arg === '-m' || arg === '--message') {
      const value = argv[i + 1];
      if (value === undefined) throw new Error(`${arg} requires a commit message`);
      options.message = value;
      i += 1;
      continue;
    }
    if (arg === '--file') {
      const value = argv[i + 1];
      if (!value) throw new Error('--file requires a path');
      options.file = value;
      i += 1;
      continue;
    }
    if (arg === '--config') {
      const value = argv[i + 1];
      if (!value) throw new Error('--config requires a path');
      options.config = value;
      i += 1;
      continue;
    }
    if (!arg.startsWith('-') && !options.file && options.message === null) {
      options.file = arg;
      continue;
    }
    throw new Error(`Unknown or duplicate argument: ${arg}`);
  }

  if (!options.help && options.message === null && !options.file) {
    throw new Error('Provide --message "...", --file <path>, or a positional commit message file');
  }

  return options;
}

function loadPolicy(configPath) {
  const policy = {
    types: [...DEFAULT_TYPES],
    headerMaxLength: 100,
    subjectMaxLength: 100,
    bodyMaxLineLength: 120,
    requireScope: false,
    allowedScopes: null,
    disallowTrailingPeriod: true,
    configLoaded: false,
    configPath,
  };

  if (!fs.existsSync(configPath)) {
    return policy;
  }

  let raw;
  try {
    raw = JSON.parse(fs.readFileSync(configPath, 'utf8'));
  } catch (err) {
    throw new Error(`Invalid JSON in config ${configPath}: ${err.message}`);
  }

  if (Array.isArray(raw.types) && raw.types.length > 0) {
    policy.types = raw.types.map((t) => String(t).toLowerCase());
  } else if (raw.rules && Array.isArray(raw.rules['type-enum']) && Array.isArray(raw.rules['type-enum'][2])) {
    policy.types = raw.rules['type-enum'][2].map((t) => String(t).toLowerCase());
  }

  if (Number.isInteger(raw.headerMaxLength)) {
    policy.headerMaxLength = raw.headerMaxLength;
  } else if (raw.rules && Array.isArray(raw.rules['header-max-length']) && Number.isInteger(raw.rules['header-max-length'][2])) {
    policy.headerMaxLength = raw.rules['header-max-length'][2];
  }

  if (Number.isInteger(raw.subjectMaxLength)) {
    policy.subjectMaxLength = raw.subjectMaxLength;
  } else if (raw.rules && Array.isArray(raw.rules['subject-max-length']) && Number.isInteger(raw.rules['subject-max-length'][2])) {
    policy.subjectMaxLength = raw.rules['subject-max-length'][2];
  }

  if (Number.isInteger(raw.bodyMaxLineLength)) {
    policy.bodyMaxLineLength = raw.bodyMaxLineLength;
  } else if (raw.rules && Array.isArray(raw.rules['body-max-line-length']) && Number.isInteger(raw.rules['body-max-line-length'][2])) {
    policy.bodyMaxLineLength = raw.rules['body-max-line-length'][2];
  }

  if (typeof raw.requireScope === 'boolean') {
    policy.requireScope = raw.requireScope;
  } else if (raw.rules && Array.isArray(raw.rules['scope-empty'])) {
    const [level, condition] = raw.rules['scope-empty'];
    if (level === 2 && condition === 'never') policy.requireScope = true;
  }

  if (Array.isArray(raw.allowedScopes) && raw.allowedScopes.length > 0) {
    policy.allowedScopes = raw.allowedScopes.map((s) => String(s));
  } else if (raw.rules && Array.isArray(raw.rules['scope-enum']) && Array.isArray(raw.rules['scope-enum'][2])) {
    policy.allowedScopes = raw.rules['scope-enum'][2].map((s) => String(s));
  }

  policy.configLoaded = true;
  return policy;
}

function stripComments(message) {
  return message
    .split(/\r?\n/)
    .filter((line) => !line.startsWith('#'))
    .join('\n')
    .trim();
}

function isDisallowedSubjectCase(subject) {
  if (!subject) return null;
  if (subject === subject.toUpperCase() && /[A-Z]/.test(subject)) {
    return 'upper-case';
  }
  const words = subject.split(/\s+/);
  if (words.length >= 2 && words.every((w) => /^[A-Z][a-z]+/.test(w))) {
    return 'start-case';
  }
  if (/^[A-Z][a-z]/.test(subject)) {
    return 'sentence-case';
  }
  return null;
}

function validateMessage(rawMessage, policy) {
  const cleaned = stripComments(rawMessage);
  const errors = [];
  const warnings = [];

  if (!cleaned) {
    return {
      ok: false,
      header: '',
      parsed: null,
      errors: ['Commit message must not be empty.'],
      warnings: [],
    };
  }

  const lines = cleaned.split('\n');
  const header = lines[0].trim();

  for (const prefix of IGNORED_PREFIXES) {
    if (header.startsWith(prefix)) {
      return {
        ok: true,
        skipped: true,
        header,
        parsed: null,
        errors: [],
        warnings: [`Skipped validation for git-generated message starting with "${prefix}".`],
      };
    }
  }

  if (header.length > policy.headerMaxLength) {
    errors.push(`Header exceeds max length of ${policy.headerMaxLength} characters (got ${header.length}).`);
  }

  const match = HEADER_RE.exec(header);
  if (!match) {
    errors.push(
      'Header must match Conventional Commits format: <type>(<scope>)!: <subject> (scope and ! are optional).',
    );
    return { ok: false, header, parsed: null, errors, warnings };
  }

  const type = match[1];
  const scope = match[2] ?? null;
  const breaking = Boolean(match[3]);
  const subject = match[4];

  if (!policy.types.includes(type)) {
    errors.push(`Invalid commit type "${type}". Allowed types: ${policy.types.join(', ')}.`);
  }

  if (policy.requireScope && !scope) {
    errors.push('Commit scope is required by policy.');
  }

  if (scope && policy.allowedScopes && !policy.allowedScopes.includes(scope)) {
    errors.push(`Invalid scope "${scope}". Allowed scopes: ${policy.allowedScopes.join(', ')}.`);
  }

  if (subject.length > policy.subjectMaxLength) {
    errors.push(`Subject exceeds max length of ${policy.subjectMaxLength} characters (got ${subject.length}).`);
  }

  if (policy.disallowTrailingPeriod && subject.endsWith('.')) {
    errors.push('Subject must not end with a trailing period.');
  }

  const badCase = isDisallowedSubjectCase(subject);
  if (badCase) {
    errors.push(`Subject must not use ${badCase}; use lowercase imperative mood (e.g. "add label sync").`);
  }

  if (lines.length > 1 && lines[1].trim() !== '') {
    errors.push('Leave one blank line between the commit header and body.');
  }

  for (let i = 2; i < lines.length; i += 1) {
    if (lines[i].length > policy.bodyMaxLineLength && !/^https?:\/\//.test(lines[i].trim())) {
      warnings.push(`Body line ${i + 1} exceeds recommended ${policy.bodyMaxLineLength} characters (${lines[i].length}).`);
    }
  }

  return {
    ok: errors.length === 0,
    skipped: false,
    header,
    parsed: { type, scope, breaking, subject },
    errors,
    warnings,
  };
}

function main() {
  let options;
  try {
    options = parseArgs(process.argv.slice(2));
  } catch (err) {
    process.stderr.write(`Error: ${err.message}\n`);
    process.exit(2);
  }

  if (options.help) {
    printHelp();
    process.exit(0);
  }

  let policy;
  try {
    policy = loadPolicy(path.resolve(options.config));
  } catch (err) {
    process.stderr.write(`Error: ${err.message}\n`);
    process.exit(1);
  }

  let rawMessage;
  if (options.message !== null) {
    rawMessage = options.message;
  } else {
    const filePath = path.resolve(options.file);
    if (!fs.existsSync(filePath)) {
      process.stderr.write(`Error: commit message file not found: ${filePath}\n`);
      process.exit(2);
    }
    rawMessage = fs.readFileSync(filePath, 'utf8');
  }

  const result = validateMessage(rawMessage, policy);
  const output = {
    ...result,
    configLoaded: policy.configLoaded,
    configPath: policy.configPath,
  };

  if (options.json) {
    process.stdout.write(`${JSON.stringify(output, null, 2)}\n`);
  } else if (result.ok) {
    process.stdout.write(`Commit message PASSED: ${result.header}\n`);
    for (const warning of result.warnings) {
      process.stdout.write(`  [WARN] ${warning}\n`);
    }
  } else {
    process.stderr.write(`Commit message FAILED: ${result.header || '(empty)'}\n`);
    for (const err of result.errors) {
      process.stderr.write(`  [ERROR] ${err}\n`);
    }
    for (const warning of result.warnings) {
      process.stderr.write(`  [WARN] ${warning}\n`);
    }
  }

  process.exit(result.ok ? 0 : 1);
}

main();
