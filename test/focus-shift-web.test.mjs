// Runs templates/focus-shift/scripts/focus-shift/focus-shift.mjs against
// test/fixtures/focus-shift/inputs.html in headless Chrome at device scale 1
// and 2. good-* inputs must pass, bad-* inputs must fail.
// Needs playwright or playwright-core, and a browser it can launch: set
// FOCUS_SHIFT_PLAYWRIGHT to a directory with node_modules/playwright(-core),
// and FOCUS_SHIFT_CHANNEL=chrome to use the installed Google Chrome.
// Exits 0 on pass, 1 on fail, 3 when Playwright is not available (skipped).
import { createRequire } from 'node:module';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { dirname, join } from 'node:path';
import { checkFocusShift } from '../templates/focus-shift/scripts/focus-shift/focus-shift.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const req = createRequire(join(process.env.FOCUS_SHIFT_PLAYWRIGHT ?? here, 'noop.js'));
let pw;
for (const name of ['playwright', 'playwright-core']) {
  try { pw = req(name); break; } catch {}
}
if (!pw) { console.log('focus-shift web: skipped (no playwright or playwright-core)'); process.exit(3); }

const url = pathToFileURL(join(here, 'fixtures/focus-shift/inputs.html')).href;
const browser = await pw.chromium.launch({ channel: process.env.FOCUS_SHIFT_CHANNEL || undefined, headless: true });
let fail = 0;
try {
  for (const dpr of [1, 2]) {
    const ctx = await browser.newContext({ deviceScaleFactor: dpr, viewport: { width: 500, height: 500 } });
    const page = await ctx.newPage();
    await page.goto(url);
    for (const id of ['good-input', 'good-textarea', 'good-editable', 'bad-border', 'bad-font', 'bad-pad']) {
      // Fewer zooms and offsets than the default, to keep the test under a minute.
      const r = await checkFocusShift(page, `#${id}`, { zooms: [1, 1.25], offsets: [[0, 0], [0.25, 0.375]] });
      const want = id.startsWith('good') ? 'pass' : 'fail';
      const got = r.failures.length ? 'fail' : 'pass';
      const mark = want === got ? 'ok  ' : 'FAIL';
      if (want !== got) fail = 1;
      console.log(`  ${mark} dpr ${dpr} #${id}: ${got} (${r.samples.length} samples)${r.failures.length ? ', first: ' + r.failures[0] : ''}`);
      if (want !== got && process.env.FOCUS_SHIFT_VERBOSE) console.log(r.report);
    }
    await ctx.close();
  }
} finally {
  await browser.close();
}
process.exit(fail);
