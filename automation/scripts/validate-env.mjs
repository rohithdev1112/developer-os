#!/usr/bin/env node
/**
 * Enterprise Developer OS -- Environment File Validator
 *
 * Pure Node.js (20+/22+) zero-dependency validator comparing an example env file
 * against an actual env file. NEVER prints secret values.
 *
 * Checks:
 *   - Missing keys present in example file but absent from env file
 *   - Empty required keys (unless marked `# optional` or passed via --optional)
 *   - Leftover placeholder values (CHANGE_ME, YOUR_, REPLACE_WITH_, TODO, <...>)
 *   - Short secret values on secret-like keys
 *   - Extra keys present in env file but undocumented in example file (warning)
 *
 * Usage:
 *   node ./automation/scripts/validate-env.mjs
 *   node ./automation/scripts/validate-env.mjs --example .env.example --env .env
 *   node ./automation/scripts/validate-env.mjs --min-secret-length 32 --strict --json
 */

import fs from 'node:fs';
import path from 'node:path';

const SECRET_KEY_PATTERN =
  /(?:^|_)(?:SECRET|TOKEN|PASSWORD|PASSWD|PRIVATE_KEY|API_KEY|APIKEY|AUTH_KEY|ENCRYPTION_KEY|SIGNING_KEY|JWT|CLIENT_SECRET|WEBHOOK_SECRET|DB_PASS|ACCESS_KEY)(?:_|$)/i;

const PLACEHOLDER_PATTERNS = [
  /CHANGE_ME/i,
  /YOUR_[A-Z0-9_]+/,
  /REPLACE_WITH_/i,
  /\bCHANGEME\b/i,
  /\bTODO\b/i,
  /^<[^>]+>$/,
  /\$\{[A-Z0-9_]+\}/,
  /^xxx+$/i,
];

const PLACEHOLDER_SECRET_HOSTS = [/example\.com/i, /localhost\.localdomain/i];

const DEFAULT_MIN_SECRET_LENGTH = 24;

function printHelp() {
  const lines = [
    'Usage: node ./automation/scripts/validate-env.mjs [options]',
    '',
    'Options:',
    '  --example <path>             Path to example env template (default: .env.example)',
    '  --env <path>                 Path to target env file to validate (default: .env)',
    `  --min-secret-length <n>      Minimum length for secret-like keys (default: ${DEFAULT_MIN_SECRET_LENGTH})`,
    '  --optional <KEY1,KEY2>       Comma-separated keys allowed to be empty',
    '  --allow-missing-env          Exit 0 if --env does not exist (reports warning)',
    '  --strict                     Treat warnings (extra keys) as errors',
    '  --json                       Output structured JSON report (values never included)',
    '  -h, --help                   Show this help text',
    '',
    'Security note: secret values are never printed in stdout, stderr, or JSON output.',
  ];
  process.stdout.write(`${lines.join('\n')}\n`);
}

function parseArgs(argv) {
  const options = {
    example: '.env.example',
    env: '.env',
    minSecretLength: DEFAULT_MIN_SECRET_LENGTH,
    optional: new Set(),
    allowMissingEnv: false,
    strict: false,
    json: false,
    help: false,
  };

  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === '-h' || arg === '--help') {
      options.help = true;
      return options;
    }
    if (arg === '--example') {
      const value = argv[i + 1];
      if (!value) throw new Error('--example requires a file path');
      options.example = value;
      i += 1;
      continue;
    }
    if (arg === '--env') {
      const value = argv[i + 1];
      if (!value) throw new Error('--env requires a file path');
      options.env = value;
      i += 1;
      continue;
    }
    if (arg === '--min-secret-length') {
      const raw = argv[i + 1];
      const parsed = Number.parseInt(raw ?? '', 10);
      if (!Number.isInteger(parsed) || parsed < 8) {
        throw new Error('--min-secret-length must be an integer >= 8');
      }
      options.minSecretLength = parsed;
      i += 1;
      continue;
    }
    if (arg === '--optional') {
      const raw = argv[i + 1];
      if (raw === undefined) throw new Error('--optional requires a comma-separated key list');
      for (const item of raw.split(',')) {
        const key = item.trim();
        if (key) options.optional.add(key);
      }
      i += 1;
      continue;
    }
    if (arg === '--allow-missing-env') {
      options.allowMissingEnv = true;
      continue;
    }
    if (arg === '--strict') {
      options.strict = true;
      continue;
    }
    if (arg === '--json') {
      options.json = true;
      continue;
    }
    throw new Error(`Unknown option: ${arg}`);
  }

  return options;
}

function stripInlineComment(rawValue) {
  const trimmed = rawValue.trim();
  if (trimmed.length === 0) {
    return { value: '', comment: '' };
  }

  const firstChar = trimmed[0];
  if (firstChar === '"' || firstChar === "'") {
    let escaped = false;
    let closeIndex = -1;
    for (let i = 1; i < trimmed.length; i += 1) {
      const ch = trimmed[i];
      if (firstChar === '"' && ch === '\\' && !escaped) {
        escaped = true;
        continue;
      }
      if (ch === firstChar && !escaped) {
        closeIndex = i;
        break;
      }
      escaped = false;
    }
    if (closeIndex !== -1) {
      const inner = trimmed.slice(1, closeIndex);
      const rest = trimmed.slice(closeIndex + 1).trim();
      const comment = rest.startsWith('#') ? rest.slice(1).trim() : '';
      return { value: inner, comment };
    }
  }

  const hashIndex = trimmed.indexOf(' #');
  if (hashIndex !== -1) {
    return {
      value: trimmed.slice(0, hashIndex).trim(),
      comment: trimmed.slice(hashIndex + 2).trim(),
    };
  }
  const tabHashIndex = trimmed.indexOf('\t#');
  if (tabHashIndex !== -1) {
    return {
      value: trimmed.slice(0, tabHashIndex).trim(),
      comment: trimmed.slice(tabHashIndex + 2).trim(),
    };
  }

  return { value: trimmed, comment: '' };
}

function parseEnvFile(filePath) {
  const content = fs.readFileSync(filePath, 'utf8');
  const lines = content.split(/\r?\n/);
  const entries = new Map();
  let previousLineOptional = false;

  for (let i = 0; i < lines.length; i += 1) {
    const rawLine = lines[i];
    const trimmed = rawLine.trim();

    if (trimmed.length === 0) {
      previousLineOptional = false;
      continue;
    }
    if (trimmed.startsWith('#')) {
      if (/\boptional\b/i.test(trimmed)) {
        previousLineOptional = true;
      }
      continue;
    }

    const normalized = trimmed.startsWith('export ') ? trimmed.slice(7).trim() : trimmed;
    const eqIndex = normalized.indexOf('=');
    if (eqIndex <= 0) {
      previousLineOptional = false;
      continue;
    }

    const key = normalized.slice(0, eqIndex).trim();
    if (!/^[A-Za-z_][A-Za-z0-9_]*$/.test(key)) {
      previousLineOptional = false;
      continue;
    }

    const rawValue = normalized.slice(eqIndex + 1);
    const { value, comment } = stripInlineComment(rawValue);
    const isOptional = previousLineOptional || /\boptional\b/i.test(comment);

    entries.set(key, {
      key,
      hasValue: value.length > 0,
      length: value.length,
      isPlaceholder: isPlaceholderValue(key, value),
      isOptional,
      line: i + 1,
    });
    previousLineOptional = false;
  }

  return entries;
}

function isPlaceholderValue(key, value) {
  if (!value) return false;
  for (const pattern of PLACEHOLDER_PATTERNS) {
    if (pattern.test(value)) return true;
  }
  if (SECRET_KEY_PATTERN.test(key)) {
    for (const hostPattern of PLACEHOLDER_SECRET_HOSTS) {
      if (hostPattern.test(value)) return true;
    }
  }
  return false;
}

function isSecretLikeKey(key) {
  if (/URL$|URI$/i.test(key)) return false;
  return SECRET_KEY_PATTERN.test(key);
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

  const examplePath = path.resolve(options.example);
  const envPath = path.resolve(options.env);

  if (!fs.existsSync(examplePath)) {
    process.stderr.write(`Error: example env file not found: ${examplePath}\n`);
    process.exit(2);
  }

  if (!fs.existsSync(envPath)) {
    const report = {
      ok: options.allowMissingEnv,
      example: examplePath,
      env: envPath,
      errors: options.allowMissingEnv
        ? []
        : [{ code: 'ENV_FILE_MISSING', key: null, message: 'Target env file does not exist.' }],
      warnings: options.allowMissingEnv
        ? [{ code: 'ENV_FILE_MISSING', key: null, message: 'Target env file does not exist (allowed).' }]
        : [],
    };
    emitReport(report, options.json);
    process.exit(report.ok ? 0 : 1);
  }

  const exampleEntries = parseEnvFile(examplePath);
  const envEntries = parseEnvFile(envPath);

  const errors = [];
  const warnings = [];

  for (const [key, exampleMeta] of exampleEntries.entries()) {
    const actual = envEntries.get(key);
    const isOptional = exampleMeta.isOptional || options.optional.has(key);

    if (!actual) {
      if (isOptional) {
        warnings.push({
          code: 'MISSING_OPTIONAL_KEY',
          key,
          message: `Optional key "${key}" is not set in env file.`,
        });
      } else {
        errors.push({
          code: 'MISSING_KEY',
          key,
          message: `Required key "${key}" is missing from env file.`,
        });
      }
      continue;
    }

    if (!actual.hasValue) {
      if (!isOptional) {
        errors.push({
          code: 'EMPTY_REQUIRED_KEY',
          key,
          message: `Required key "${key}" is empty at line ${actual.line}.`,
        });
      }
      continue;
    }

    if (actual.isPlaceholder) {
      errors.push({
        code: 'PLACEHOLDER_VALUE',
        key,
        message: `Key "${key}" still contains a placeholder value at line ${actual.line}.`,
      });
      continue;
    }

    if (isSecretLikeKey(key) && actual.length < options.minSecretLength) {
      errors.push({
        code: 'SHORT_SECRET',
        key,
        message: `Secret key "${key}" at line ${actual.line} is shorter than minimum ${options.minSecretLength} characters (value redacted).`,
      });
    }
  }

  for (const [key, actual] of envEntries.entries()) {
    if (exampleEntries.has(key)) continue;

    if (actual.isPlaceholder) {
      errors.push({
        code: 'PLACEHOLDER_VALUE',
        key,
        message: `Extra key "${key}" still contains a placeholder value at line ${actual.line}.`,
      });
    } else if (isSecretLikeKey(key) && actual.hasValue && actual.length < options.minSecretLength) {
      errors.push({
        code: 'SHORT_SECRET',
        key,
        message: `Extra secret key "${key}" at line ${actual.line} is shorter than minimum ${options.minSecretLength} characters (value redacted).`,
      });
    }

    warnings.push({
      code: 'EXTRA_KEY',
      key,
      message: `Key "${key}" is present in env file but absent from example template.`,
    });
  }

  const failed = errors.length > 0 || (options.strict && warnings.length > 0);
  const report = {
    ok: !failed,
    example: examplePath,
    env: envPath,
    summary: {
      exampleKeys: exampleEntries.size,
      envKeys: envEntries.size,
      errorCount: errors.length,
      warningCount: warnings.length,
    },
    errors,
    warnings,
  };

  emitReport(report, options.json);
  process.exit(failed ? 1 : 0);
}

function emitReport(report, asJson) {
  if (asJson) {
    process.stdout.write(`${JSON.stringify(report, null, 2)}\n`);
    return;
  }

  if (report.errors.length > 0) {
    process.stderr.write(`ENV VALIDATION FAILED (${report.errors.length} error(s), ${report.warnings.length} warning(s)):\n`);
    for (const err of report.errors) {
      process.stderr.write(`  [ERROR][${err.code}] ${err.message}\n`);
    }
  }
  if (report.warnings.length > 0) {
    const stream = report.ok ? process.stdout : process.stderr;
    stream.write(`Warnings (${report.warnings.length}):\n`);
    for (const warn of report.warnings) {
      stream.write(`  [WARN][${warn.code}] ${warn.message}\n`);
    }
  }
  if (report.ok) {
    process.stdout.write('ENV validation PASSED (values never printed).\n');
  }
}

main();
