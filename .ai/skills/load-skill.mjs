#!/usr/bin/env node
/**
 * Zero-dependency external skill resolver & loader metadata CLI.
 * References external skill clones declared in ./registry.json without copying them.
 */

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const REGISTRY_PATH = path.join(__dirname, 'registry.json');

function loadRegistry() {
  const raw = fs.readFileSync(REGISTRY_PATH, 'utf8');
  return JSON.parse(raw);
}

function isInsideRoot(rootDir, targetPath) {
  const rel = path.relative(rootDir, targetPath);
  return rel === '' || (!rel.startsWith('..') && !path.isAbsolute(rel));
}

function resolveSkill(registry, skill) {
  const source = registry.sources.find((s) => s.id === skill.source);
  if (!source) {
    return {
      skillId: skill.id,
      status: 'error',
      reason: `Unknown source "${skill.source}"`,
    };
  }

  const configuredRoot = process.env[source.envPathVar];
  const fallbackAbs = path.resolve(__dirname, skill.fallbackDoc);
  const adapterAbs = path.resolve(__dirname, source.adapter);
  const requiredRulesAbs = (skill.requiredRules || []).map((r) => path.resolve(__dirname, r));

  if (!configuredRoot || configuredRoot.trim() === '') {
    return {
      skillId: skill.id,
      source: source.id,
      envPathVar: source.envPathVar,
      status: 'fallback',
      reason: `Environment variable ${source.envPathVar} is not set.`,
      adapterPath: adapterAbs,
      fallbackDoc: fs.existsSync(fallbackAbs) ? fallbackAbs : null,
      requiredRules: requiredRulesAbs,
    };
  }

  if (!fs.existsSync(configuredRoot)) {
    return {
      skillId: skill.id,
      source: source.id,
      envPathVar: source.envPathVar,
      status: 'fallback',
      reason: `Configured root path does not exist: ${configuredRoot}`,
      adapterPath: adapterAbs,
      fallbackDoc: fs.existsSync(fallbackAbs) ? fallbackAbs : null,
      requiredRules: requiredRulesAbs,
    };
  }

  const realRoot = fs.realpathSync(configuredRoot);
  const candidate = path.resolve(realRoot, skill.relativePath);

  if (!isInsideRoot(realRoot, candidate)) {
    return {
      skillId: skill.id,
      source: source.id,
      status: 'blocked',
      reason: 'Resolved path escapes configured skill root.',
    };
  }

  if (!fs.existsSync(candidate)) {
    return {
      skillId: skill.id,
      source: source.id,
      envPathVar: source.envPathVar,
      status: 'fallback',
      reason: `Skill path not found inside ${source.envPathVar}: ${skill.relativePath}`,
      adapterPath: adapterAbs,
      fallbackDoc: fs.existsSync(fallbackAbs) ? fallbackAbs : null,
      requiredRules: requiredRulesAbs,
    };
  }

  const realCandidate = fs.realpathSync(candidate);
  if (!isInsideRoot(realRoot, realCandidate)) {
    return {
      skillId: skill.id,
      source: source.id,
      status: 'blocked',
      reason: 'Symlink target escapes configured skill root.',
    };
  }

  return {
    skillId: skill.id,
    source: source.id,
    trustTier: source.trustTier,
    status: 'resolved',
    externalPath: realCandidate,
    adapterPath: adapterAbs,
    requiredRules: requiredRulesAbs,
    fallbackDoc: fs.existsSync(fallbackAbs) ? fallbackAbs : null,
    precedence: registry.policy.precedence,
  };
}

function main() {
  const args = process.argv.slice(2);
  const registry = loadRegistry();

  if (args.length === 0 || args.includes('--help') || args.includes('-h')) {
    console.log('Usage:');
    console.log('  node ./.ai/skills/load-skill.mjs --list');
    console.log('  node ./.ai/skills/load-skill.mjs --tag <tag>');
    console.log('  node ./.ai/skills/load-skill.mjs <skill-id>');
    process.exit(0);
  }

  if (args.includes('--list')) {
    const summary = {
      policy: registry.policy,
      sources: registry.sources.map((s) => ({
        id: s.id,
        envPathVar: s.envPathVar,
        configured: Boolean(process.env[s.envPathVar]),
        trustTier: s.trustTier,
      })),
      skills: registry.skills.map((k) => ({
        id: k.id,
        source: k.source,
        tags: k.tags,
      })),
    };
    console.log(JSON.stringify(summary, null, 2));
    process.exit(0);
  }

  const tagIdx = args.indexOf('--tag');
  if (tagIdx !== -1) {
    const tag = args[tagIdx + 1];
    if (!tag) {
      console.error('Error: --tag requires a value.');
      process.exit(1);
    }
    const matches = registry.skills
      .filter((k) => k.tags.includes(tag))
      .map((k) => resolveSkill(registry, k));
    console.log(JSON.stringify(matches, null, 2));
    process.exit(0);
  }

  const skillId = args[0];
  const skill = registry.skills.find((k) => k.id === skillId);
  if (!skill) {
    console.error(`Error: Unknown skill id "${skillId}". Use --list to view registered skills.`);
    process.exit(1);
  }

  const result = resolveSkill(registry, skill);
  console.log(JSON.stringify(result, null, 2));
  process.exit(result.status === 'blocked' || result.status === 'error' ? 1 : 0);
}

main();
