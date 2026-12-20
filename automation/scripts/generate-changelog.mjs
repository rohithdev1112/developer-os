#!/usr/bin/env node
/**
 * Enterprise Developer OS -- Conventional Commits Changelog Generator
 *
 * Pure Node.js (20+/22+) zero-dependency changelog generator reading git history
 * and mapping commit types using ../configs/changelog.config.json (with safe
 * built-in defaults if absent).
 *
 * Usage:
 *   node ./automation/scripts/generate-changelog.mjs --dry-run
 *   node ./automation/scripts/generate-changelog.mjs --since v1.0.0 --version 1.1.0 --dry-run
 *   node ./automation/scripts/generate-changelog.mjs --version 1.1.0 --output CHANGELOG.md
 */

import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const SCRIPT_DIR = path.dirname(fileURLToPath(import.meta.url));
const DEFAULT_CONFIG_PATH = path.resolve(SCRIPT_DIR, '..', 'configs', 'changelog.config.json');

const DEFAULT_SECTIONS = [
  { type: 'feat', section: 'Features', hidden: false },
  { type: 'fix', section: 'Bug Fixes', hidden: false },
  { type: 'security', section: 'Security', hidden: false },
  { type: 'perf', section: 'Performance Improvements', hidden: false },
  { type: 'refactor', section: 'Code Refactoring', hidden: false },
  { type: 'docs', section: 'Documentation', hidden: false },
  { type: 'test', section: 'Tests', hidden: true },
  { type: 'build', section: 'Build System', hidden: true },
  { type: 'ci', section: 'Continuous Integration', hidden: true },
  { type: 'chore', section: 'Chores', hidden: true },
  { type: 'style', section: 'Styles', hidden: true },
  { type: 'revert', section: 'Reverts', hidden: false },
];

const CONVENTIONAL_HEADER_RE = /^([a-z][a-z0-9-]*)(?:\(([^)]+)\))?(!)?:\s+(.+)$/i;
const BREAKING_FOOTER_RE = /^BREAKING[ -]CHANGE:\s*(.+)$/im;
const REF_SAFE_RE = /^[A-Za-z0-9._/^~:-]+$/;

function printHelp() {
  const lines = [
    'Usage: node ./automation/scripts/generate-changelog.mjs [options]',
    '',
    'Options:',
    '  --since <ref>        Starting git ref/tag (default: latest reachable tag, else full history)',
    '  --until <ref>        Ending git ref (default: HEAD)',
    '  --version <ver>      Release heading version (default: Unreleased)',
    '  --date <YYYY-MM-DD>  Release date (default: current UTC date)',
    '  --config <path>      Path to changelog JSON config (default: ../configs/changelog.config.json)',
    '  --output <path>      Write/prepend entry to changelog markdown file',
    '  --repo <path>        Git repository directory (default: cwd)',
    '  --include-all        Include hidden commit types (chore, ci, test, etc.)',
    '  --dry-run            Print generated changelog to stdout without writing files',
    '  --json               Output structured JSON summary',
    '  -h, --help           Show this help text',
  ];
  process.stdout.write(`${lines.join('\n')}\n`);
}

function parseArgs(argv) {
  const options = {
    since: null,
    until: 'HEAD',
    version: 'Unreleased',
    date: new Date().toISOString().slice(0, 10),
    config: DEFAULT_CONFIG_PATH,
    output: null,
    repo: process.cwd(),
    includeAll: false,
    dryRun: false,
    json: false,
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
    if (arg === '--json') {
      options.json = true;
      continue;
    }
    if (arg === '--include-all') {
      options.includeAll = true;
      continue;
    }
    const pairFlags = ['--since', '--until', '--version', '--date', '--config', '--output', '--repo'];
    if (pairFlags.includes(arg)) {
      const value = argv[i + 1];
      if (!value) throw new Error(`${arg} requires a value`);
      options[arg.slice(2)] = value;
      i += 1;
      continue;
    }
    throw new Error(`Unknown option: ${arg}`);
  }

  if (options.since && !REF_SAFE_RE.test(options.since)) {
    throw new Error(`Invalid --since git ref: ${options.since}`);
  }
  if (!REF_SAFE_RE.test(options.until)) {
    throw new Error(`Invalid --until git ref: ${options.until}`);
  }
  if (!/^\d{4}-\d{2}-\d{2}$/.test(options.date)) {
    throw new Error('--date must be YYYY-MM-DD');
  }

  return options;
}

function loadConfig(configPath) {
  const defaults = {
    breakingSection: 'Breaking Changes',
    types: DEFAULT_SECTIONS,
    configLoaded: false,
    configPath,
  };

  if (!fs.existsSync(configPath)) {
    return defaults;
  }

  let parsed;
  try {
    parsed = JSON.parse(fs.readFileSync(configPath, 'utf8'));
  } catch (err) {
    throw new Error(`Failed to parse changelog config ${configPath}: ${err.message}`);
  }

  let types = DEFAULT_SECTIONS;
  if (Array.isArray(parsed.types)) {
    types = parsed.types
      .filter((item) => item && typeof item.type === 'string' && typeof item.section === 'string')
      .map((item) => ({
        type: item.type.toLowerCase(),
        section: item.section,
        hidden: Boolean(item.hidden),
      }));
  } else if (parsed.sections && typeof parsed.sections === 'object') {
    types = Object.entries(parsed.sections).map(([type, section]) => ({
      type: type.toLowerCase(),
      section: String(section),
      hidden: false,
    }));
  } else if (parsed.typeMap && typeof parsed.typeMap === 'object') {
    types = Object.entries(parsed.typeMap).map(([type, section]) => ({
      type: type.toLowerCase(),
      section: String(section),
      hidden: false,
    }));
  }

  return {
    breakingSection:
      typeof parsed.breakingSection === 'string' && parsed.breakingSection.trim()
        ? parsed.breakingSection.trim()
        : defaults.breakingSection,
    types: types.length > 0 ? types : DEFAULT_SECTIONS,
    configLoaded: true,
    configPath,
  };
}

function runGit(repo, args) {
  return execFileSync('git', args, {
    cwd: repo,
    encoding: 'utf8',
    stdio: ['ignore', 'pipe', 'pipe'],
  });
}

function detectLatestTag(repo) {
  try {
    const tag = runGit(repo, ['describe', '--tags', '--abbrev=0']).trim();
    return tag || null;
  } catch {
    return null;
  }
}

function fetchCommits(repo, since, until) {
  const format = '%H%x1f%h%x1f%s%x1f%b%x1e';
  const args = ['log', `--format=${format}`];
  args.push(since ? `${since}..${until}` : until);

  let raw;
  try {
    raw = runGit(repo, args);
  } catch (err) {
    const stderr = err && err.stderr ? String(err.stderr).trim() : err.message;
    throw new Error(`git log failed: ${stderr}`);
  }

  if (!raw.trim()) {
    return [];
  }

  const commits = [];
  for (const record of raw.split('\x1e')) {
    const cleaned = record.trim();
    if (!cleaned) continue;
    const parts = cleaned.split('\x1f');
    if (parts.length < 4) continue;
    commits.push({
      hash: parts[0],
      shortHash: parts[1],
      subject: parts[2].trim(),
      body: parts.slice(3).join('\x1f').trim(),
    });
  }
  return commits;
}

function categorizeCommits(commits, config, includeAll) {
  const typeMeta = new Map();
  const sectionOrder = [];

  for (const entry of config.types) {
    typeMeta.set(entry.type.toLowerCase(), entry);
    if (!sectionOrder.includes(entry.section)) {
      sectionOrder.push(entry.section);
    }
  }

  const breaking = [];
  const sections = new Map();
  const unparsed = [];

  for (const commit of commits) {
    const headerMatch = CONVENTIONAL_HEADER_RE.exec(commit.subject);
    if (!headerMatch) {
      unparsed.push(commit);
      continue;
    }

    const type = headerMatch[1].toLowerCase();
    const scope = headerMatch[2] ? headerMatch[2].trim() : null;
    const bang = Boolean(headerMatch[3]);
    const description = headerMatch[4].trim();
    const breakingFooterMatch = BREAKING_FOOTER_RE.exec(commit.body);

    if (bang || breakingFooterMatch) {
      breaking.push({
        scope,
        description: breakingFooterMatch ? breakingFooterMatch[1].trim() : description,
        shortHash: commit.shortHash,
      });
    }

    const meta = typeMeta.get(type);
    if (!meta) {
      if (includeAll) {
        const fallbackSection = 'Other Changes';
        if (!sections.has(fallbackSection)) sections.set(fallbackSection, []);
        sections.get(fallbackSection).push({ scope, description, shortHash: commit.shortHash });
      }
      continue;
    }

    if (meta.hidden && !includeAll) {
      continue;
    }

    if (!sections.has(meta.section)) {
      sections.set(meta.section, []);
    }
    sections.get(meta.section).push({ scope, description, shortHash: commit.shortHash });
  }

  return { breaking, sections, sectionOrder, unparsed };
}

function formatEntryLine(item) {
  const prefix = item.scope ? `**${item.scope}:** ` : '';
  return `- ${prefix}${item.description} (\`${item.shortHash}\`)`;
}

function renderMarkdown(version, date, config, categorized) {
  const heading =
    version.toLowerCase() === 'unreleased'
      ? '## [Unreleased]'
      : `## [${version}] - ${date}`;

  const lines = [heading, ''];

  if (categorized.breaking.length > 0) {
    lines.push(`### ${config.breakingSection}`, '');
    for (const item of categorized.breaking) {
      lines.push(formatEntryLine(item));
    }
    lines.push('');
  }

  let hasSectionItems = categorized.breaking.length > 0;
  for (const sectionName of categorized.sectionOrder) {
    const items = categorized.sections.get(sectionName);
    if (!items || items.length === 0) continue;
    hasSectionItems = true;
    lines.push(`### ${sectionName}`, '');
    for (const item of items) {
      lines.push(formatEntryLine(item));
    }
    lines.push('');
  }

  const otherItems = categorized.sections.get('Other Changes');
  if (otherItems && otherItems.length > 0) {
    hasSectionItems = true;
    lines.push('### Other Changes', '');
    for (const item of otherItems) {
      lines.push(formatEntryLine(item));
    }
    lines.push('');
  }

  if (!hasSectionItems) {
    lines.push('_No notable Conventional Commit changes in this range._', '');
  }

  return `${lines.join('\n').trimEnd()}\n`;
}

function writeChangelog(outputPath, entryMarkdown) {
  const resolved = path.resolve(outputPath);
  if (!fs.existsSync(resolved)) {
    const header = [
      '# Changelog',
      '',
      'All notable changes to this project are documented in this file.',
      'This project adheres to [Semantic Versioning](https://semver.org/) and [Conventional Commits](https://www.conventionalcommits.org/).',
      '',
      '',
    ].join('\n');
    fs.writeFileSync(resolved, `${header}${entryMarkdown}`, 'utf8');
    return;
  }

  const existing = fs.readFileSync(resolved, 'utf8');
  const firstHeading = existing.search(/^##\s+/m);
  if (firstHeading !== -1) {
    const updated = `${existing.slice(0, firstHeading)}${entryMarkdown}\n${existing.slice(firstHeading)}`;
    fs.writeFileSync(resolved, updated, 'utf8');
  } else {
    fs.writeFileSync(resolved, `${existing.trimEnd()}\n\n${entryMarkdown}`, 'utf8');
  }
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

  let config;
  try {
    config = loadConfig(path.resolve(options.config));
  } catch (err) {
    process.stderr.write(`Error: ${err.message}\n`);
    process.exit(1);
  }

  const since = options.since ?? detectLatestTag(options.repo);
  let commits;
  try {
    commits = fetchCommits(options.repo, since, options.until);
  } catch (err) {
    process.stderr.write(`Error: ${err.message}\n`);
    process.exit(1);
  }

  const categorized = categorizeCommits(commits, config, options.includeAll);
  const markdown = renderMarkdown(options.version, options.date, config, categorized);

  let wroteFile = false;
  if (options.output && !options.dryRun) {
    writeChangelog(options.output, markdown);
    wroteFile = true;
  }

  if (options.json) {
    const summary = {
      version: options.version,
      date: options.date,
      since,
      until: options.until,
      configLoaded: config.configLoaded,
      configPath: config.configPath,
      commitCount: commits.length,
      breakingCount: categorized.breaking.length,
      unparsedCount: categorized.unparsed.length,
      dryRun: options.dryRun,
      wroteFile,
      markdown,
    };
    process.stdout.write(`${JSON.stringify(summary, null, 2)}\n`);
    return;
  }

  process.stdout.write(markdown);
  if (options.output && options.dryRun) {
    process.stderr.write(`\n[dry-run] Would update ${path.resolve(options.output)} (${commits.length} commit(s) scanned).\n`);
  }
}

main();
