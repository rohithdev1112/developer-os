#!/usr/bin/env node
/**
 * Enterprise Developer OS -- SemVer Version Bumper
 *
 * Pure Node.js (20+/22+) zero-dependency SemVer bumper for JSON manifests
 * (default: package.json). Supports patch, minor, major, and prerelease bumps
 * with JSON output.
 *
 * Usage:
 *   node ./automation/scripts/bump-version.mjs patch
 *   node ./automation/scripts/bump-version.mjs --dry-run minor
 *   node ./automation/scripts/bump-version.mjs prerelease --preid rc --file package.json
 *   node ./automation/scripts/bump-version.mjs --set 2.0.0 --dry-run
 */

import fs from 'node:fs';
import path from 'node:path';

const VALID_BUMPS = new Set(['patch', 'minor', 'major', 'prerelease']);
const SEMVER_REGEX =
  /^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:-((?:0|[1-9]\d*|\d*[a-zA-Z-][0-9a-zA-Z-]*)(?:\.(?:0|[1-9]\d*|\d*[a-zA-Z-][0-9a-zA-Z-]*))*))?(?:\+([0-9a-zA-Z-]+(?:\.[0-9a-zA-Z-]+)*))?$/;
const PREID_REGEX = /^[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*$/;

function printHelp() {
  const lines = [
    'Usage: node ./automation/scripts/bump-version.mjs <patch|minor|major|prerelease> [options]',
    '',
    'Options:',
    '  --file <path>      JSON file containing a top-level "version" field (default: package.json)',
    '  --preid <id>       Prerelease identifier (e.g. alpha, beta, rc; default: rc)',
    '  --set <x.y.z>      Explicit target SemVer version instead of relative bump',
    '  --dry-run          Compute and print JSON result without writing the file',
    '  -h, --help         Show this help text',
  ];
  process.stdout.write(`${lines.join('\n')}\n`);
}

function parseArgs(argv) {
  const options = {
    bumpType: null,
    file: 'package.json',
    preid: null,
    setVersion: null,
    dryRun: false,
    help: false,
  };

  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === '-h' || arg === '--help') {
      options.help = true;
      return options;
    }
    if (arg === '--dry-run') {
      options.dryRun = true;
      continue;
    }
    if (arg === '--file') {
      const value = argv[i + 1];
      if (!value) throw new Error('--file requires a path');
      options.file = value;
      i += 1;
      continue;
    }
    if (arg === '--preid') {
      const value = argv[i + 1];
      if (!value || !PREID_REGEX.test(value)) {
        throw new Error('--preid must match [0-9A-Za-z.-]+');
      }
      options.preid = value;
      i += 1;
      continue;
    }
    if (arg === '--set') {
      const value = argv[i + 1];
      if (!value || !SEMVER_REGEX.test(value)) {
        throw new Error('--set requires a valid SemVer 2.0.0 version string');
      }
      options.setVersion = value;
      i += 1;
      continue;
    }
    if (!arg.startsWith('-') && VALID_BUMPS.has(arg)) {
      if (options.bumpType !== null) {
        throw new Error(`Multiple bump types specified: ${options.bumpType}, ${arg}`);
      }
      options.bumpType = arg;
      continue;
    }
    throw new Error(`Unknown or invalid argument: ${arg}`);
  }

  if (!options.help && !options.setVersion && !options.bumpType) {
    throw new Error('Specify a bump type (patch|minor|major|prerelease) or --set <version>');
  }
  if (options.setVersion && options.bumpType) {
    throw new Error('Cannot combine --set with a relative bump type');
  }

  return options;
}

function parseSemVer(version) {
  const match = SEMVER_REGEX.exec(version);
  if (!match) {
    throw new Error(`Current version "${version}" is not valid SemVer 2.0.0`);
  }
  return {
    major: Number.parseInt(match[1], 10),
    minor: Number.parseInt(match[2], 10),
    patch: Number.parseInt(match[3], 10),
    prerelease: match[4] ? match[4].split('.') : [],
  };
}

function computeNextVersion(current, bumpType, preid) {
  const parsed = parseSemVer(current);
  const { major, minor, patch, prerelease } = parsed;

  if (bumpType === 'major') {
    if (minor === 0 && patch === 0 && prerelease.length > 0) {
      return `${major}.0.0`;
    }
    return `${major + 1}.0.0`;
  }
  if (bumpType === 'minor') {
    if (patch === 0 && prerelease.length > 0) {
      return `${major}.${minor}.0`;
    }
    return `${major}.${minor + 1}.0`;
  }
  if (bumpType === 'patch') {
    if (prerelease.length > 0) {
      return `${major}.${minor}.${patch}`;
    }
    return `${major}.${minor}.${patch + 1}`;
  }
  if (bumpType === 'prerelease') {
    const id = preid ?? (prerelease.length > 0 && Number.isNaN(Number(prerelease[0])) ? prerelease[0] : 'rc');
    if (prerelease.length === 0) {
      return `${major}.${minor}.${patch + 1}-${id}.0`;
    }
    const last = prerelease[prerelease.length - 1];
    if (prerelease[0] === id && /^\d+$/.test(last)) {
      const nextParts = [...prerelease.slice(0, -1), String(Number.parseInt(last, 10) + 1)];
      return `${major}.${minor}.${patch}-${nextParts.join('.')}`;
    }
    if (!preid && /^\d+$/.test(last)) {
      const nextParts = [...prerelease.slice(0, -1), String(Number.parseInt(last, 10) + 1)];
      return `${major}.${minor}.${patch}-${nextParts.join('.')}`;
    }
    return `${major}.${minor}.${patch}-${id}.0`;
  }

  throw new Error(`Unsupported bump type: ${bumpType}`);
}

function detectFormatting(rawText) {
  const eol = rawText.includes('\r\n') ? '\r\n' : '\n';
  const match = /\r?\n( +|\t)"/.exec(rawText);
  const indent = match ? match[1] : 2;
  const trailingNewline = rawText.endsWith('\n');
  return { eol, indent, trailingNewline };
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

  const targetPath = path.resolve(options.file);
  if (!fs.existsSync(targetPath)) {
    process.stderr.write(`Error: file not found: ${targetPath}\n`);
    process.exit(2);
  }

  const rawText = fs.readFileSync(targetPath, 'utf8');
  let manifest;
  try {
    manifest = JSON.parse(rawText);
  } catch (err) {
    process.stderr.write(`Error: invalid JSON in ${targetPath}: ${err.message}\n`);
    process.exit(1);
  }

  if (!manifest || typeof manifest !== 'object' || typeof manifest.version !== 'string') {
    process.stderr.write(`Error: ${targetPath} must contain a string "version" field\n`);
    process.exit(1);
  }

  const previousVersion = manifest.version;
  let nextVersion;
  try {
    nextVersion = options.setVersion
      ? options.setVersion
      : computeNextVersion(previousVersion, options.bumpType, options.preid);
  } catch (err) {
    process.stderr.write(`Error: ${err.message}\n`);
    process.exit(1);
  }

  let updated = false;
  if (!options.dryRun) {
    manifest.version = nextVersion;
    const { eol, indent, trailingNewline } = detectFormatting(rawText);
    let serialized = JSON.stringify(manifest, null, indent).replace(/\n/g, eol);
    if (trailingNewline) {
      serialized += eol;
    }
    fs.writeFileSync(targetPath, serialized, 'utf8');
    updated = true;
  }

  const result = {
    file: targetPath,
    bumpType: options.setVersion ? 'set' : options.bumpType,
    preid: options.preid,
    previousVersion,
    nextVersion,
    dryRun: options.dryRun,
    updated,
  };

  process.stdout.write(`${JSON.stringify(result, null, 2)}\n`);
}

main();
