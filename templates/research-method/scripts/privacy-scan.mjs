#!/usr/bin/env node
// privacy-scan: find private details in files before they go to a public repo or site.
//
// Usage: node scripts/privacy-scan.mjs [--terms FILE]... [--allow REGEX]... PATH...
//
// PATH can be a file or a directory (walked; .git and node_modules skipped, binary files skipped).
// Built-in rules flag private IPv4 addresses, home-directory paths, email addresses, LAN or tailnet
// hostnames and MAC addresses. --terms adds your own list: one term per line, '#' comments, matched
// case-insensitively as a whole word; a line 're:<regex>' is a case-insensitive regex. Keep the terms
// file in the private repo, never in the public one: the list itself is private.
// --allow REGEX drops any match the regex matches (repeatable), e.g. --allow 'example\.(com|org)'.
//
// Exit 0 clean, 1 findings, 2 usage error. No dependencies.

import { readFileSync, readdirSync, statSync } from 'node:fs';
import { join } from 'node:path';

const BUILTIN = [
  ['private-ip', /\b(?:10\.\d{1,3}|192\.168|172\.(?:1[6-9]|2\d|3[01])|100\.(?:6[4-9]|[7-9]\d|1[01]\d|12[0-7]))\.\d{1,3}\.\d{1,3}\b/g],
  ['home-path', /(?:\/Users|\/home)\/(?!<|\$|\{|you\b|user\b|me\b|username\b|runner\b|Shared\b)[A-Za-z0-9._-]+/g],
  ['home-path', /\b[A-Z]:\\Users\\(?!<|%|you\b|user\b|username\b|Public\b)[A-Za-z0-9._-]+/g],
  ['email', /\b[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}\b/g],
  ['lan-host', /\b[A-Za-z0-9][A-Za-z0-9-]*(?:\.[A-Za-z0-9-]+)*\.(?:local|lan|internal|home\.arpa|ts\.net)\b/g],
  ['mac-address', /\b[0-9A-Fa-f]{2}(?::[0-9A-Fa-f]{2}){5}\b/g],
];

// Matches that look private but are public by design.
const DEFAULT_ALLOW = [
  /noreply@/i,
  /@(?:example\.(?:com|org|net)|users\.noreply\.github\.com)$/i,
  /^(?:[a-z]+@)?(?:localhost|example)\.local$/i,
];

const SKIP_DIRS = new Set(['.git', 'node_modules', '.scratch']);
const MAX_BYTES = 5 * 1024 * 1024;

function usage(msg) {
  if (msg) process.stderr.write(`privacy-scan: ${msg}\n`);
  process.stderr.write('usage: node privacy-scan.mjs [--terms FILE]... [--allow REGEX]... PATH...\n');
  process.exit(2);
}

function escapeRe(s) {
  return s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

function loadTerms(file) {
  const rules = [];
  for (const raw of readFileSync(file, 'utf8').split('\n')) {
    const line = raw.trim();
    if (!line || line.startsWith('#')) continue;
    if (line.startsWith('re:')) {
      rules.push(['term', new RegExp(line.slice(3), 'gi')]);
    } else {
      rules.push(['term', new RegExp(`(?<![A-Za-z0-9])${escapeRe(line)}(?![A-Za-z0-9])`, 'gi')]);
    }
  }
  return rules;
}

function walk(path, out) {
  let st;
  try {
    st = statSync(path);
  } catch (e) {
    usage(`cannot read ${path}: ${e.code}`);
  }
  if (st.isDirectory()) {
    for (const name of readdirSync(path).sort()) {
      if (SKIP_DIRS.has(name)) continue;
      walk(join(path, name), out);
    }
  } else if (st.isFile()) {
    if (st.size > MAX_BYTES) process.stderr.write(`skip ${path}: larger than 5 MB, scan it separately\n`);
    else out.push(path);
  }
}

const args = process.argv.slice(2);
const rules = [...BUILTIN];
const allow = [...DEFAULT_ALLOW];
const paths = [];
for (let i = 0; i < args.length; i++) {
  const a = args[i];
  if (a === '--terms') {
    if (!args[i + 1]) usage('--terms needs a file');
    rules.push(...loadTerms(args[++i]));
  } else if (a === '--allow') {
    if (!args[i + 1]) usage('--allow needs a regex');
    allow.push(new RegExp(args[++i], 'i'));
  } else if (a === '-h' || a === '--help') {
    usage();
  } else if (a.startsWith('--')) {
    usage(`unknown flag ${a}`);
  } else {
    paths.push(a);
  }
}
if (paths.length === 0) usage('no paths given');

const files = [];
for (const p of paths) walk(p, files);

let findings = 0;
for (const file of files) {
  const buf = readFileSync(file);
  if (buf.subarray(0, 8192).includes(0)) continue; // binary
  const lines = buf.toString('utf8').split('\n');
  lines.forEach((line, idx) => {
    for (const [name, re] of rules) {
      re.lastIndex = 0;
      let m;
      while ((m = re.exec(line)) !== null) {
        if (m[0].length === 0) {
          re.lastIndex++;
          continue;
        }
        if (allow.some((a) => a.test(m[0]))) continue;
        findings++;
        process.stdout.write(`${file}:${idx + 1}:${m.index + 1}: [${name}] ${m[0]}\n`);
      }
    }
  });
}

if (findings > 0) {
  process.stdout.write(`\n${findings} finding(s) in ${files.length} file(s). Fix them, or --allow what is public by design.\n`);
  process.exit(1);
}
process.stdout.write(`clean: ${files.length} file(s), no private details found.\n`);
