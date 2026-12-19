#!/usr/bin/env node
// docs-check: mechanical checks for project docs that make claims.
//
// Usage: node scripts/docs-check.mjs [--root DIR] [--readme-kb N] [--doc-kb N] [--prefixes a,b,c] [--skip DIR]...
//                                    [--strict] [FILE...]
//
// With no FILE, checks README.md and docs/**/*.md under --root (default: cwd), skipping docs/templates/ and
// docs/methods/ (skeletons with placeholders, and method docs that quote the patterns on purpose). --skip adds a
// directory (relative to --root) to skip.
// Errors (exit 1):
//   size        README over --readme-kb (default 4), any other doc over --doc-kb (default 15)
//   link        a relative Markdown link whose target does not exist
//   path        an inline-code path under one of --prefixes (default scripts,docs,tools,src,tests,bin,records)
//               that does not exist under --root (a missing directory, written with a trailing '/', is a warning)
// Warnings (exit 0 unless --strict):
//   clock-time  a clock time in prose (history belongs in git, not in docs)
//   date        a calendar date in prose (fine on a result row; not in narrative)
//   chatter     notes about agents, sessions or work in progress
//   missing     "X was not recorded": record it on the next run, or leave the number out
//   claim       "first to", "the only ... that", "fastest", "state of the art" and similar: needs the table that
//               proves it, with the machine and the set compared, or it goes
//   exclaim     an exclamation mark in prose
// Code blocks, inline code and HTML comments are ignored by the prose rules. No dependencies.

import { readFileSync, readdirSync, statSync, existsSync } from 'node:fs';
import { join, dirname, resolve, relative, basename } from 'node:path';

function usage(msg) {
  if (msg) process.stderr.write(`docs-check: ${msg}\n`);
  process.stderr.write('usage: node docs-check.mjs [--root DIR] [--readme-kb N] [--doc-kb N] [--prefixes a,b] [--skip DIR]... [--strict] [FILE...]\n');
  process.exit(2);
}

const opts = { root: process.cwd(), readmeKb: 4, docKb: 15, strict: false, files: [],
  skip: [join('docs', 'templates'), join('docs', 'methods')],
  prefixes: ['scripts', 'docs', 'tools', 'src', 'tests', 'bin', 'records'] };
const argv = process.argv.slice(2);
for (let i = 0; i < argv.length; i++) {
  const a = argv[i];
  const next = () => (argv[i + 1] !== undefined ? argv[++i] : usage(`${a} needs a value`));
  if (a === '--root') opts.root = resolve(next());
  else if (a === '--readme-kb') opts.readmeKb = Number(next());
  else if (a === '--doc-kb') opts.docKb = Number(next());
  else if (a === '--prefixes') opts.prefixes = next().split(',').map((s) => s.trim()).filter(Boolean);
  else if (a === '--skip') opts.skip.push(next().replace(/\/+$/, ''));
  else if (a === '--strict') opts.strict = true;
  else if (a === '-h' || a === '--help') usage();
  else if (a.startsWith('--')) usage(`unknown flag ${a}`);
  else opts.files.push(resolve(a));
}

function walkMd(dir, out) {
  for (const name of readdirSync(dir).sort()) {
    const p = join(dir, name);
    const st = statSync(p);
    if (st.isDirectory()) {
      if (opts.skip.includes(relative(opts.root, p))) continue;
      walkMd(p, out);
    } else if (name.endsWith('.md')) out.push(p);
  }
}

if (opts.files.length === 0) {
  const readme = join(opts.root, 'README.md');
  if (existsSync(readme)) opts.files.push(readme);
  const docs = join(opts.root, 'docs');
  if (existsSync(docs)) walkMd(docs, opts.files);
  if (opts.files.length === 0) usage(`no Markdown files to check under ${opts.root} (README.md, docs/ outside the skipped dirs)`);
}

// Blank out code and comments but keep line structure, so line numbers stay right.
const blank = (m) => m.replace(/[^\n]/g, ' ');
function proseOnly(text) {
  return text
    .replace(/<!--[\s\S]*?-->/g, blank)
    .replace(/^(```|~~~)[\s\S]*?^\1/gm, blank)
    .replace(/`[^`\n]*`/g, blank);
}
function withoutFences(text) {
  return text.replace(/<!--[\s\S]*?-->/g, blank).replace(/^(```|~~~)[\s\S]*?^\1/gm, blank);
}

const WARN_RULES = [
  ['clock-time', /\b(?:[01]?\d|2[0-3]):[0-5]\d(?::[0-5]\d)?\b(?!\s*(?:ratio|aspect))/g],
  ['date', /\b(?:19|20)\d\d-(?:0[1-9]|1[0-2])-(?:0[1-9]|[12]\d|3[01])\b/g],
  ['chatter', /\b(?:another agent|other agents?'s?|this session|earlier today|this morning|yesterday|for now|TODO|FIXME|WIP)\b/g],
  ['missing', /\b(?:was|were) not (?:recorded|measured|captured|logged)\b/gi],
  ['claim', /\b(?:(?:the|a) first (?:\w+ ){0,3}to\b|first[- ]ever|world'?s (?:first|fastest|best)|the only (?:\w+ ){0,3}(?:that|to|which)\b|fastest|best[- ]in[- ]class|state[- ]of[- ]the[- ]art|unprecedented|unmatched|blazing(?:ly)?|lightning[- ]fast)\b/gi],
  ['exclaim', /[A-Za-z0-9)]!(?=\s|$)/g],
];

const issues = [];
const add = (level, file, line, rule, text) => issues.push({ level, file, line, rule, text });

for (const file of opts.files) {
  const rel = relative(opts.root, file) || basename(file);
  let raw;
  try {
    raw = readFileSync(file, 'utf8');
  } catch (e) {
    add('error', rel, 0, 'read', e.message);
    continue;
  }
  const kb = Buffer.byteLength(raw) / 1024;
  const isReadme = basename(file).toLowerCase() === 'readme.md' && dirname(file) === opts.root;
  const budget = isReadme ? opts.readmeKb : opts.docKb;
  if (kb > budget) add('error', rel, 0, 'size', `${kb.toFixed(1)} KB, budget ${budget} KB: cut it, move row data to a JSONL file`);

  const noFences = withoutFences(raw).split('\n');
  const prose = proseOnly(raw).split('\n');

  noFences.forEach((line, i) => {
    // Relative links: [text](target) and ![alt](target)
    for (const m of line.matchAll(/\]\(([^)\s]+)(?:\s+"[^"]*")?\)/g)) {
      let target = m[1];
      if (/^(?:[a-z][a-z0-9+.-]*:|#|\/\/)/i.test(target) || /[<{$]/.test(target)) continue;
      target = decodeURIComponent(target.split('#')[0].split('?')[0]);
      if (!target) continue;
      const abs = target.startsWith('/') ? join(opts.root, target) : resolve(dirname(file), target);
      if (!existsSync(abs)) add('error', rel, i + 1, 'link', `${m[1]} does not exist`);
    }
    // Inline-code paths under known prefixes
    for (const m of line.matchAll(/`([^`\s]+)`/g)) {
      const p = m[1].replace(/^\.\//, '').replace(/[:#].*$/, '');
      const top = p.split('/')[0];
      if (!p.includes('/') || !opts.prefixes.includes(top)) continue;
      if (/[*?<>{}$|[\]]/.test(p)) continue;
      if (existsSync(join(opts.root, p))) continue;
      if (p.endsWith('/')) add('warn', rel, i + 1, 'dir', `\`${m[1]}\` does not exist yet under the root`);
      else add('error', rel, i + 1, 'path', `\`${m[1]}\` does not exist under the root`);
    }
  });

  prose.forEach((line, i) => {
    for (const [rule, re] of WARN_RULES) {
      re.lastIndex = 0;
      for (const m of line.matchAll(re)) add('warn', rel, i + 1, rule, m[0]);
    }
  });
}

let errors = 0;
let warns = 0;
for (const it of issues) {
  if (it.level === 'error') errors++;
  else warns++;
  process.stdout.write(`${it.file}:${it.line}: ${it.level} [${it.rule}] ${it.text}\n`);
}
const fail = errors > 0 || (opts.strict && warns > 0);
process.stdout.write(`${fail ? 'FAIL' : 'ok'}: ${opts.files.length} file(s), ${errors} error(s), ${warns} warning(s)\n`);
process.exit(fail ? 1 : 0);
