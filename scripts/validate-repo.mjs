#!/usr/bin/env node
/**
 * Enterprise Developer OS — Repository Integrity Validator
 *
 * Pure Node.js (20+) validator with zero external dependencies.
 * Checks:
 *   1. Non-empty, non-stub Markdown files (default minimum: 200 bytes)
 *   2. Valid JSON syntax for .json, .code-workspace, and .code-snippets files
 *   3. Internal relative Markdown links resolve to existing files or directories
 *   4. Basic secret / credential pattern scanning (aligned with .gitleaks.toml)
 *
 * Usage:
 *   node ./scripts/validate-repo.mjs                  # Run all checks
 *   node ./scripts/validate-repo.mjs --json           # Validate JSON files only
 *   node ./scripts/validate-repo.mjs --links          # Validate internal Markdown links only
 *   node ./scripts/validate-repo.mjs --min-bytes 200  # Override minimum Markdown byte size
 *   node ./scripts/validate-repo.mjs --no-links       # Skip Markdown link validation
 *   node ./scripts/validate-repo.mjs --no-secrets     # Skip secret pattern scan
 *   node ./scripts/validate-repo.mjs --root <path>    # Validate a specific directory
 *   node ./scripts/validate-repo.mjs --help           # Show usage
 */

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const SCRIPT_DIR = path.dirname(fileURLToPath(import.meta.url));
const DEFAULT_ROOT = path.resolve(SCRIPT_DIR, '..');
const DEFAULT_MIN_MD_BYTES = 200;

const IGNORED_DIRS = new Set([
  '.git',
  'node_modules',
  'vendor',
  'dist',
  'build',
  '.next',
  'coverage',
  '.turbo',
  '.cache',
]);

const JSON_EXTENSIONS = new Set(['.json', '.code-workspace', '.code-snippets']);
const YAML_EXTENSIONS = new Set(['.yml', '.yaml']);
const SCRIPT_EXTENSIONS = new Set(['.ps1', '.psm1', '.sh', '.bash', '.mjs', '.cjs', '.js']);

const SECRET_ALLOWLIST_PATHS = [
  /\.env\.example$/i,
  /\.env\..*\.example$/i,
  /(^|\/)\.gitleaks\.toml$/i,
  /(^|\/)\.ai\/security\/secrets\.md$/i,
  /(^|\/)scripts\/validate-repo\.mjs$/i,
  /(^|\/)scripts\/validate-repo\.ps1$/i,
  /(^|\/)scripts\/check-secrets\.ps1$/i,
];

const SECRET_ALLOWLIST_REGEXES = [
  /CHANGE_ME/i,
  /REPLACE_WITH_/i,
  /YOUR_[A-Z0-9_]+/,
  /EXAMPLE/i,
  /example\.com/i,
  /placeholder/i,
  /<[^>]+>/,
  /\$\{[A-Z0-9_]+\}/,
  /\$[A-Z_][A-Z0-9_]*/,
];

const SECRET_PATTERNS = [
  {
    id: 'private-key',
    description: 'Private key header detected',
    regex: /-----BEGIN (?:RSA |EC |DSA |OPENSSH |PGP )?PRIVATE KEY-----/,
  },
  {
    id: 'aws-access-key',
    description: 'AWS access key ID detected',
    regex: /\b(?:AKIA|ASIA)[0-9A-Z]{16}\b/,
  },
  {
    id: 'github-token',
    description: 'GitHub personal access or app token detected',
    regex: /\b(?:ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{36,}\b/,
  },
  {
    id: 'github-fine-grained-token',
    description: 'GitHub fine-grained PAT detected',
    regex: /\bgithub_pat_[A-Za-z0-9_]{22,}\b/,
  },
  {
    id: 'slack-token',
    description: 'Slack token detected',
    regex: /\bxox[baprs]-[0-9A-Za-z-]{10,}\b/,
  },
  {
    id: 'stripe-live-key',
    description: 'Stripe live secret/restricted key detected',
    regex: /\b(?:sk|rk)_live_[0-9A-Za-z]{20,}\b/,
  },
  {
    id: 'generic-env-secret',
    description: 'High-entropy secret or password assignment detected',
    regex:
      /(?:api_key|apikey|secret_key|private_key|access_token|auth_token|db_password|jwt_secret)\s*[:=]\s*["']([A-Za-z0-9+/=_-]{20,})["']/i,
  },
  {
    id: 'postgres-uri-credentials',
    description: 'PostgreSQL connection URI with embedded credentials',
    regex: /postgres(?:ql)?:\/\/[^:\s]+:[^@\s<>{}$]+@[^/\s]+\/[^\s"']+/,
  },
  {
    id: 'mysql-uri-credentials',
    description: 'MySQL connection URI with embedded credentials',
    regex: /mysql:\/\/[^:\s]+:[^@\s<>{}$]+@[^/\s]+\/[^\s"']+/,
  },
  {
    id: 'mongodb-uri-credentials',
    description: 'MongoDB connection URI with embedded credentials',
    regex: /mongodb(?:\+srv)?:\/\/[^:\s]+:[^@\s<>{}$]+@[^\s"']+/,
  },
];

function printHelp() {
  console.log(
    [
      'Enterprise Developer OS — Repository Validator',
      '',
      'Usage: node ./scripts/validate-repo.mjs [options]',
      '',
      'Options:',
      '  --json            Run JSON syntax validation only',
      '  --links           Run internal Markdown link validation only',
      '  --min-bytes <n>   Minimum byte size for Markdown files (default: 200)',
      '  --no-links        Skip Markdown link validation in full mode',
      '  --no-secrets      Skip secret pattern scanning in full mode',
      '  --root <path>     Root directory to validate (default: repository root)',
      '  --help, -h        Print this help message',
    ].join('\n'),
  );
}

function parseArgs(argv) {
  const options = {
    root: DEFAULT_ROOT,
    minBytes: DEFAULT_MIN_MD_BYTES,
    onlyJson: false,
    onlyLinks: false,
    noLinks: false,
    noSecrets: false,
    help: false,
  };

  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === '--json') {
      options.onlyJson = true;
    } else if (arg === '--links') {
      options.onlyLinks = true;
    } else if (arg === '--no-links') {
      options.noLinks = true;
    } else if (arg === '--no-secrets') {
      options.noSecrets = true;
    } else if (arg === '--help' || arg === '-h') {
      options.help = true;
    } else if (arg === '--min-bytes') {
      const raw = argv[i + 1];
      i += 1;
      const parsed = Number.parseInt(raw ?? '', 10);
      if (!Number.isInteger(parsed) || parsed < 0) {
        throw new Error(`Invalid value for --min-bytes: "${raw ?? ''}"`);
      }
      options.minBytes = parsed;
    } else if (arg === '--root') {
      const raw = argv[i + 1];
      i += 1;
      if (!raw) {
        throw new Error('Missing directory path after --root');
      }
      options.root = path.resolve(raw);
    } else {
      throw new Error(`Unknown option: "${arg}". Use --help for usage.`);
    }
  }

  return options;
}

function toPosixRelative(rootDir, absPath) {
  return path.relative(rootDir, absPath).split(path.sep).join('/');
}

function walkFiles(dir, collected = []) {
  const entries = fs.readdirSync(dir, { withFileTypes: true });
  for (const entry of entries) {
    if (entry.isDirectory()) {
      if (IGNORED_DIRS.has(entry.name)) {
        continue;
      }
      walkFiles(path.join(dir, entry.name), collected);
    } else if (entry.isFile()) {
      collected.push(path.join(dir, entry.name));
    }
  }
  return collected;
}

function stripFencedCodeBlocks(markdown) {
  const lines = markdown.split(/\r?\n/);
  const result = [];
  let inFence = false;
  let fenceChar = '';
  let fenceLen = 0;

  for (const line of lines) {
    const match = line.match(/^\s{0,3}(`{3,}|~{3,})/);
    if (!inFence && match) {
      inFence = true;
      fenceChar = match[1][0];
      fenceLen = match[1].length;
      result.push('');
      continue;
    }
    if (inFence) {
      const closePattern = new RegExp(`^\\s{0,3}${fenceChar}{${fenceLen},}\\s*$`);
      if (closePattern.test(line)) {
        inFence = false;
        fenceChar = '';
        fenceLen = 0;
      }
      result.push('');
      continue;
    }
    result.push(line);
  }

  return result.join('\n');
}

function stripInlineCode(line) {
  return line.replace(/`[^`]*`/g, (segment) => ' '.repeat(segment.length));
}

function isSkippableLink(rawTarget) {
  const trimmed = rawTarget.trim();
  if (!trimmed) {
    return true;
  }
  if (trimmed.startsWith('#')) {
    return true;
  }
  if (/^(?:https?|mailto|tel|ftp|data|file|conversation|vscode):/i.test(trimmed)) {
    return true;
  }
  if (trimmed.startsWith('<') && trimmed.endsWith('>')) {
    return true;
  }
  if (/[<>{}]/.test(trimmed)) {
    return true;
  }
  return false;
}

function extractMarkdownLinks(content) {
  const stripped = stripFencedCodeBlocks(content);
  const lines = stripped.split(/\r?\n/);
  const links = [];
  const linkRegex = /!?\[[^\]]*\]\(([^)\s]+)(?:\s+"[^"]*")?\)/g;

  for (let i = 0; i < lines.length; i += 1) {
    const line = stripInlineCode(lines[i]);
    let match = linkRegex.exec(line);
    while (match !== null) {
      links.push({
        target: match[1],
        line: i + 1,
      });
      match = linkRegex.exec(line);
    }
    linkRegex.lastIndex = 0;
  }

  return links;
}

function resolveLinkTarget(rootDir, filePath, rawTarget) {
  const withoutFragment = rawTarget.split('#')[0] ?? '';
  const withoutQuery = withoutFragment.split('?')[0] ?? '';
  if (!withoutQuery) {
    return null;
  }

  let decoded;
  try {
    decoded = decodeURIComponent(withoutQuery);
  } catch {
    decoded = withoutQuery;
  }

  if (decoded.startsWith('/')) {
    return path.resolve(rootDir, `.${decoded}`);
  }
  return path.resolve(path.dirname(filePath), decoded);
}

function isAllowlistedPath(relPath) {
  return SECRET_ALLOWLIST_PATHS.some((pattern) => pattern.test(relPath));
}

function isAllowlistedLine(line) {
  return SECRET_ALLOWLIST_REGEXES.some((pattern) => pattern.test(line));
}

function isBinaryExtension(ext) {
  return new Set([
    '.png',
    '.jpg',
    '.jpeg',
    '.webp',
    '.gif',
    '.ico',
    '.svgz',
    '.woff',
    '.woff2',
    '.ttf',
    '.eot',
    '.glb',
    '.gltf',
    '.hdr',
    '.exr',
    '.pdf',
    '.zip',
    '.gz',
    '.tar',
    '.7z',
    '.mp4',
    '.webm',
    '.mp3',
    '.wav',
    '.bin',
  ]).has(ext);
}

function validateJsonFile(absPath, relPath, errors) {
  try {
    const raw = fs.readFileSync(absPath, 'utf8');
    JSON.parse(raw);
  } catch (err) {
    const message = err instanceof Error ? err.message : String(err);
    errors.push(`[JSON] ${relPath}: ${message}`);
  }
}

function validateMarkdownSize(relPath, size, minBytes, errors) {
  if (size < minBytes) {
    errors.push(`[MD-STUB] ${relPath}: ${size} bytes (minimum required: ${minBytes} bytes)`);
  }
}

function validateMarkdownLinks(rootDir, absPath, relPath, content, errors) {
  const links = extractMarkdownLinks(content);
  for (const link of links) {
    if (isSkippableLink(link.target)) {
      continue;
    }
    const resolved = resolveLinkTarget(rootDir, absPath, link.target);
    if (!resolved) {
      continue;
    }
    if (!fs.existsSync(resolved)) {
      errors.push(`[LINK] ${relPath}:${link.line}: broken relative link "${link.target}"`);
    }
  }
}

function scanSecretsInFile(relPath, content, errors) {
  if (isAllowlistedPath(relPath)) {
    return;
  }
  const lines = content.split(/\r?\n/);
  for (let i = 0; i < lines.length; i += 1) {
    const line = lines[i];
    if (isAllowlistedLine(line)) {
      continue;
    }
    for (const rule of SECRET_PATTERNS) {
      if (rule.regex.test(line)) {
        errors.push(`[SECRET:${rule.id}] ${relPath}:${i + 1}: ${rule.description}`);
      }
    }
  }
}

function formatBytes(bytes) {
  if (bytes < 1024) {
    return `${bytes} B`;
  }
  if (bytes < 1024 * 1024) {
    return `${(bytes / 1024).toFixed(1)} KB`;
  }
  return `${(bytes / (1024 * 1024)).toFixed(2)} MB`;
}

function main() {
  const options = parseArgs(process.argv.slice(2));
  if (options.help) {
    printHelp();
    process.exit(0);
  }

  if (!fs.existsSync(options.root) || !fs.statSync(options.root).isDirectory()) {
    console.error(`Error: root directory does not exist: ${options.root}`);
    process.exit(1);
  }

  const runFiltered = options.onlyJson || options.onlyLinks;
  const checkJson = runFiltered ? options.onlyJson : true;
  const checkLinks = runFiltered ? options.onlyLinks : !options.noLinks;
  const checkMdSize = !runFiltered;
  const checkSecrets = !runFiltered && !options.noSecrets;

  const files = walkFiles(options.root).sort();
  const stats = {
    totalFiles: files.length,
    markdown: 0,
    json: 0,
    yaml: 0,
    scripts: 0,
    totalBytes: 0,
  };
  const errors = [];

  for (const absPath of files) {
    const relPath = toPosixRelative(options.root, absPath);
    const ext = path.extname(absPath).toLowerCase();
    const stat = fs.statSync(absPath);
    stats.totalBytes += stat.size;

    const isMarkdown = ext === '.md';
    const isJson = JSON_EXTENSIONS.has(ext);
    const isYaml = YAML_EXTENSIONS.has(ext);
    const isScript = SCRIPT_EXTENSIONS.has(ext);

    if (isMarkdown) stats.markdown += 1;
    if (isJson) stats.json += 1;
    if (isYaml) stats.yaml += 1;
    if (isScript) stats.scripts += 1;

    if (checkJson && isJson) {
      validateJsonFile(absPath, relPath, errors);
    }

    if (isMarkdown && checkMdSize) {
      validateMarkdownSize(relPath, stat.size, options.minBytes, errors);
    }

    let textContent = null;
    if (isMarkdown && checkLinks) {
      textContent = fs.readFileSync(absPath, 'utf8');
      validateMarkdownLinks(options.root, absPath, relPath, textContent, errors);
    }

    if (checkSecrets && !isBinaryExtension(ext) && stat.size <= 2 * 1024 * 1024) {
      if (textContent === null) {
        textContent = fs.readFileSync(absPath, 'utf8');
      }
      scanSecretsInFile(relPath, textContent, errors);
    }
  }

  console.log('=== Enterprise Developer OS Validation Summary ===');
  console.log(`Root:       ${options.root}`);
  console.log(`Files:      ${stats.totalFiles}`);
  console.log(`Markdown:   ${stats.markdown}`);
  console.log(`JSON:       ${stats.json}`);
  console.log(`YAML:       ${stats.yaml}`);
  console.log(`Scripts:    ${stats.scripts}`);
  console.log(`Total Size: ${stats.totalBytes} bytes (${formatBytes(stats.totalBytes)})`);
  console.log(
    `Checks:     mdSize=${checkMdSize} json=${checkJson} links=${checkLinks} secrets=${checkSecrets}`,
  );
  console.log('');

  if (errors.length > 0) {
    console.error(`Validation FAILED with ${errors.length} issue(s):`);
    for (const err of errors) {
      console.error(`  - ${err}`);
    }
    process.exit(1);
  }

  console.log('Validation PASSED with 0 issues.');
  process.exit(0);
}

try {
  main();
} catch (err) {
  const message = err instanceof Error ? err.message : String(err);
  console.error(`Validator error: ${message}`);
  process.exit(1);
}
