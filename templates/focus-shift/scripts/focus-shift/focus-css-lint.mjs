#!/usr/bin/env node
// focus-css-lint: flag CSS that moves a text input when it gains focus.
// Usage: node scripts/focus-shift/focus-css-lint.mjs [path...]   (default: .)
// Exits 1 if anything is flagged, 0 if clean. No dependencies.
//
// Checks:
//   focus-box     a :focus, :focus-visible or :focus-within rule sets a property
//                 on the element itself that changes the box or the text position
//                 (border width, padding, margin, height, line-height, font-size,
//                 transform...).
//                 Draw focus with outline, box-shadow or border-color instead.
//                 Skipped when the same selector without the focus pseudo-class
//                 in the same file sets the same value (or, for border
//                 shorthands, the same width).
//   ios-zoom      an input, textarea, select or contenteditable rule sets
//                 font-size under 16px. iOS Safari zooms the page on focus.
//   tw-focus-box  a Tailwind focus:/focus-visible:/focus-within: variant of a
//                 box utility (border-2, p-3, h-10, leading-6, text-lg, scale-105...).
//
// Reads .css .scss .less, <style> blocks and class attributes in .html .vue
// .svelte .astro, and class strings in .js .jsx .ts .tsx. Skips node_modules,
// .git, dist, build, out, .next, .scratch, coverage.
// Put `focus-shift-ok` in a comment on the line to accept a finding.
// A clean lint does not replace the rendered check (focus-shift.mjs): it cannot
// see the base rule's values in another file, inline styles, or UA defaults.

import { readFileSync, readdirSync, statSync } from 'node:fs';
import { join, extname } from 'node:path';

const SKIP_DIRS = new Set(['node_modules', '.git', 'dist', 'build', 'out', '.next', '.scratch', 'coverage', '.svelte-kit', '.turbo']);
const CSS_EXT = new Set(['.css', '.scss', '.less']);
const MARKUP_EXT = new Set(['.html', '.htm', '.vue', '.svelte', '.astro']);
const SCRIPT_EXT = new Set(['.js', '.jsx', '.ts', '.tsx', '.mjs']);

const BOX_PROPS = new RegExp('^(' + [
  'border', 'border-(top|right|bottom|left|block|inline)(-(start|end))?', 'border(-(top|right|bottom|left|block|inline)(-(start|end))?)?-(width|style)',
  'padding(-.+)?', 'margin(-.+)?', 'inset(-.+)?', 'top', 'right', 'bottom', 'left',
  '(min-|max-)?(height|width|block-size|inline-size)', 'line-height', 'font', 'font-size', 'font-weight', 'font-family',
  'letter-spacing', 'word-spacing', 'transform', 'translate', 'scale', 'zoom', 'vertical-align', 'box-sizing', 'position',
].join('|') + ')$');
const FOCUS_PSEUDO = /:focus(-visible|-within)?\b/;
// The rule styles the focused element itself (or the :focus-within container
// itself) only when the pseudo-class is in the last compound selector.
// `.field:focus-within .hint { height: auto }` styles something else.
const focusOnSubject = (sel) => FOCUS_PSEUDO.test(sel.trim().split(/\s*[>+~]\s*|\s+/).pop());
const FORM_SEL = /(^|[\s>+~,(])(input|textarea|select)\b|\[contenteditable|\.form-control\b/i;

const findings = [];
const report = (file, line, rule, msg, lines) => {
  if (lines && /focus-shift-ok/.test(lines[line - 1] ?? '')) return;
  findings.push(`${file}:${line}: ${rule}: ${msg}`);
};

// ---------------------------------------------------------------- CSS parsing

function blankComments(src) {
  // Replace comments with spaces, keep newlines, so offsets and line numbers hold.
  return src.replace(/\/\*[\s\S]*?\*\//g, (m) => m.replace(/[^\n]/g, ' '))
            .replace(/(^|[^:"'])\/\/[^\n]*/g, (m, p) => p + ' '.repeat(m.length - p.length));
}

function lineAt(src, idx) { let n = 1; for (let i = 0; i < idx; i++) if (src.charCodeAt(i) === 10) n++; return n; }

function combine(parents, child) {
  const kids = child.split(',').map((s) => s.trim()).filter(Boolean);
  if (!parents.length) return kids;
  const out = [];
  for (const p of parents) for (const k of kids) out.push(k.includes('&') ? k.replace(/&/g, p) : `${p} ${k}`);
  return out;
}

/** Returns [{ selectors: [...], decls: [{ prop, value, idx }] }] with nesting resolved. */
function parseCss(src) {
  const rules = [];
  let i = 0;
  function block(parents) {
    let buf = '', bufStart = i;
    const decls = [];
    while (i < src.length) {
      const c = src[i];
      if (c === '"' || c === "'") { const q = c; buf += c; i++; while (i < src.length && src[i] !== q) { if (src[i] === '\\') { buf += src[i++]; } buf += src[i++]; } buf += src[i++] ?? ''; continue; }
      if (c === '{') {
        const head = buf.trim(); i++;
        if (head.startsWith('@')) {
          // @media, @supports, @layer: same selectors inside. @keyframes etc: skip contents as rules of their own.
          block(/^@(media|supports|layer|container|document)\b/.test(head) ? parents : ['@skip']);
        } else if (/^#\{/.test(head) || head.includes('#{')) {
          block(parents);
        } else {
          block(combine(parents, head));
        }
        buf = ''; bufStart = i; continue;
      }
      if (c === '}') { i++; flush(); break; }
      if (c === ';') { flush(); i++; buf = ''; bufStart = i; continue; }
      buf += c; i++;
    }
    function flush() {
      const t = buf.trim();
      const m = t.match(/^([-a-zA-Z]+)\s*:\s*([\s\S]+)$/);
      if (m) decls.push({ prop: m[1].toLowerCase(), value: m[2].replace(/\s*!important\s*$/, '').trim(), idx: bufStart + buf.indexOf(t) });
      buf = '';
    }
    if (parents.length && parents[0] !== '@skip') rules.push({ selectors: parents, decls });
  }
  while (i < src.length) block([]);
  return rules;
}

function borderWidth(value) {
  const m = value.match(/\b(\d*\.?\d+(px|em|rem)|0|thin|medium|thick)\b/);
  if (m) return m[1];
  return /\bnone\b/.test(value) ? '0' : null; // a color-only value leaves the width alone
}

function lintCss(file, src, offsetLine = 0, fullLines = null) {
  const clean = blankComments(src);
  const lines = fullLines ?? src.split('\n');
  const rules = parseCss(clean);
  // Base values: selector -> prop -> value, for the "same as unfocused" skip.
  const base = new Map();
  for (const r of rules) for (const s of r.selectors) {
    if (FOCUS_PSEUDO.test(s)) continue;
    const m = base.get(s) ?? new Map();
    for (const d of r.decls) m.set(d.prop, d.value);
    base.set(s, m);
  }
  for (const r of rules) {
    const focusSels = r.selectors.filter(focusOnSubject);
    for (const d of r.decls) {
      const line = offsetLine + lineAt(clean, d.idx);
      if (focusSels.length && BOX_PROPS.test(d.prop)) {
        const isBorder = /^border/.test(d.prop) && !/-style$/.test(d.prop);
        if (isBorder && !/width$/.test(d.prop) && borderWidth(d.value) === null) continue; // border: red
        const same = focusSels.every((s) => {
          const b = base.get(s.replace(/:focus(-visible|-within)?\b/g, '').replace(/\s+/g, ' ').trim());
          if (!b || !b.has(d.prop)) return false;
          return isBorder ? borderWidth(b.get(d.prop)) === borderWidth(d.value) : b.get(d.prop) === d.value;
        });
        if (!same) {
          report(file, line, 'focus-box', `${focusSels[0]} { ${d.prop}: ${d.value} } changes the box or text position on focus; use outline, box-shadow or border-color`, lines);
        }
      }
      if (d.prop === 'font-size' && r.selectors.some((s) => FORM_SEL.test(s))) {
        const m = d.value.match(/^(\d*\.?\d+)(px|rem|em)$/);
        if (m) {
          const px = m[2] === 'px' ? +m[1] : +m[1] * 16;
          if (px < 16) report(file, line, 'ios-zoom', `${r.selectors[0]} { font-size: ${d.value} } is under 16px; iOS Safari zooms the page when it is focused`, lines);
        }
      }
    }
  }
}

// ----------------------------------------------------------------- Tailwind

const TW_BOX = new RegExp(String.raw`(?:^|[\s"'\x60{(])((?:[\w-]+:)*?(?:group-|peer-)?focus(?:-visible|-within)?:(?:[\w-]+:)*` +
  String.raw`(?:border(?:-[xytrblse])?(?:-(?:0|2|4|8|\[[^\]\s]+\]))?|-?[pm][xytrblse]?-[\w.\[\]/]+|[hw]-[\w.\[\]/]+|min-[hw]-[\w.\[\]/]+|max-[hw]-[\w.\[\]/]+|` +
  String.raw`leading-[\w.\[\]]+|text-(?:xs|sm|base|lg|[2-9]?xl|\[\d[^\]]*\])|font-(?:thin|extralight|light|normal|medium|semibold|bold|extrabold|black)|tracking-[\w\[\].-]+|` +
  String.raw`-?scale-[\w\[\].]+|-?translate-[xy]-[\w\[\]./]+|-?(?:top|bottom|left|right|inset)-[\w\[\]./]+))(?=[\s"'\x60})]|$)`, 'g');

function lintClasses(file, src) {
  const lines = src.split('\n');
  lines.forEach((text, n) => {
    for (const m of text.matchAll(TW_BOX)) {
      report(file, n + 1, 'tw-focus-box', `${m[1]} changes the box or text position on focus; use focus:ring-*, focus:outline-* or focus:border-<color>`, lines);
    }
  });
}

// --------------------------------------------------------------------- files

function lintFile(file) {
  const ext = extname(file).toLowerCase();
  let src;
  try { src = readFileSync(file, 'utf8'); } catch { return; }
  if (CSS_EXT.has(ext)) return lintCss(file, src);
  if (MARKUP_EXT.has(ext)) {
    const lines = src.split('\n');
    for (const m of src.matchAll(/<style\b[^>]*>([\s\S]*?)<\/style>/gi)) {
      const start = m.index + m[0].indexOf('>') + 1;
      lintCss(file, m[1], lineAt(src, start) - 1, lines);
    }
    return lintClasses(file, src);
  }
  if (SCRIPT_EXT.has(ext)) return lintClasses(file, src);
}

function walk(p) {
  let st;
  try { st = statSync(p); } catch { process.stderr.write(`skip ${p}: not found\n`); return; }
  if (st.isDirectory()) {
    for (const e of readdirSync(p)) if (!SKIP_DIRS.has(e)) walk(join(p, e));
  } else lintFile(p);
}

const args = process.argv.slice(2);
for (const p of args.length ? args : ['.']) walk(p);
for (const f of findings) process.stdout.write(f + '\n');
process.stdout.write(findings.length ? `focus-css-lint: ${findings.length} finding(s)\n` : 'focus-css-lint: clean\n');
process.exit(findings.length ? 1 : 0);
