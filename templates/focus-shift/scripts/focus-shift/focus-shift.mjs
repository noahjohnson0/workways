// focus-shift.mjs: the focus-shift check for web text inputs, for Playwright.
//
// Renders an <input>, <textarea> or contenteditable in four states
// (placeholder, text, focused with text, focused empty) at several zooms and
// sub-pixel offsets, finds the drawn glyph pixels in each, and reports any
// state whose text or box moved against the placeholder state by more than
// the tolerance (CSS px).
//
//   import { checkFocusShift } from '../scripts/focus-shift/focus-shift.mjs';
//
//   test('composer does not move on focus', async ({ page }) => {
//     await page.goto('/chat');
//     const r = await checkFocusShift(page, '#composer');
//     expect(r.failures, r.report).toEqual([]);
//   });
//
// Run it under each deviceScaleFactor you ship to (1, 2, 3): make one
// browser context per scale, or a Playwright project per scale.
//
// Glyph pixels are found by taking each screenshot twice, once as styled and
// once with the text and placeholder colors set to transparent, and diffing.
// Borders, outlines, focus rings and backgrounds are the same in both and drop
// out. The caret is hidden. No dependencies: the PNGs are decoded in the page
// with createImageBitmap and an OffscreenCanvas.

const STYLE_ID = 'focus-shift-check-style';
const CSS = `
[data-fs-check], [data-fs-check] * { caret-color: transparent !important; }
[data-fs-noink], [data-fs-noink] *, [data-fs-noink]::placeholder,
[data-fs-noink]::before, [data-fs-noink]::after,
[data-fs-noink] *::before, [data-fs-noink] *::after {
  color: transparent !important; -webkit-text-fill-color: transparent !important;
  text-shadow: none !important; text-decoration-color: transparent !important;
}`;

export const STATES = ['placeholder', 'text', 'focusedText', 'focusedEmpty'];

/**
 * @param {import('playwright').Page} page
 * @param {string} selector  the input, textarea or contenteditable
 * @param {object} [opts]
 * @param {string} [opts.text]      words to type; default the placeholder's own words
 * @param {number[]} [opts.zooms]   CSS scale() values applied to the frame element
 * @param {number[][]} [opts.offsets] [x, y] sub-pixel translate() values, CSS px
 * @param {number} [opts.tolerance] allowed move in CSS px (default 0.4)
 * @param {string} [opts.frame]     selector of the element to scale; default the input's parent.
 *                                  Its box is also checked (a composer that grows on focus).
 * @param {'click'|'focus'} [opts.focusBy] how to focus (default click, as a user does)
 * @param {number} [opts.margin]    px around the input box to capture (default 6)
 */
export async function checkFocusShift(page, selector, opts = {}) {
  const zooms = opts.zooms ?? [1, 0.8, 1.25, 1.5];
  const offsets = opts.offsets ?? [[0, 0], [0.25, 0.375], [0.5, 0.5]];
  const tolerance = opts.tolerance ?? 0.4;
  const margin = opts.margin ?? 6;
  const focusBy = opts.focusBy ?? 'click';
  const input = page.locator(selector).first();

  await page.evaluate(({ id, css }) => {
    if (!document.getElementById(id)) {
      const s = document.createElement('style');
      s.id = id; s.textContent = css;
      document.head.appendChild(s);
    }
  }, { id: STYLE_ID, css: CSS });

  const setup = await input.evaluate((el, frameSel) => {
    el.setAttribute('data-fs-check', '');
    const frame = frameSel ? document.querySelector(frameSel) : el.parentElement;
    frame.setAttribute('data-fs-frame', '');
    const ph = el.getAttribute('placeholder') ?? el.getAttribute('data-placeholder') ?? el.getAttribute('aria-placeholder');
    return {
      placeholder: ph && ph.trim() ? ph : null,
      saved: { transform: frame.style.transform, origin: frame.style.transformOrigin },
    };
  }, opts.frame ?? null);
  const text = opts.text ?? setup.placeholder ?? 'Type a message';
  const dpr = await page.evaluate(() => window.devicePixelRatio);

  const samples = [];
  const failures = [];
  const fmt = (v) => (Math.round(v * 1000) / 1000).toString();

  try {
    for (const zoom of zooms) {
      for (const [ox, oy] of offsets) {
        await page.locator('[data-fs-frame]').evaluate((f, t) => {
          f.style.transformOrigin = '0 0';
          f.style.transform = t;
        }, `translate(${ox}px, ${oy}px) scale(${zoom})`);
        let ref = null;
        let clip = null;
        for (const state of STATES) {
          await setState(page, input, state, text, focusBy);
          const boxes = await input.evaluate((el) => {
            const r = (e) => { const b = e.getBoundingClientRect(); return { x: b.x, y: b.y, width: b.width, height: b.height }; };
            return { input: r(el), frame: r(document.querySelector('[data-fs-frame]')) };
          });
          if (!clip) {
            // Fixed per zoom/offset so every state is captured from the same rect.
            const b = boxes.input;
            clip = {
              x: Math.max(0, Math.floor(b.x - margin)), y: Math.max(0, Math.floor(b.y - margin)),
              width: Math.ceil(b.width + 2 * margin), height: Math.ceil(b.height + 2 * margin),
            };
          }
          const withInk = await shot(page, clip);
          await input.evaluate((el) => el.setAttribute('data-fs-noink', ''));
          const noInk = await shot(page, clip);
          await input.evaluate((el) => el.removeAttribute('data-fs-noink'));
          const px = await diffInk(page, withInk, noInk);
          const ink = px && {
            top: clip.y + px.top / dpr, bottom: clip.y + px.bottom / dpr,
            left: clip.x + px.left / dpr, right: clip.x + px.right / dpr,
            centerX: clip.x + px.centerX / dpr, centerY: clip.y + px.centerY / dpr,
          };
          const sample = { state, zoom, offset: [ox, oy], dpr, ...boxes, ink };
          samples.push(sample);
          if (!ref) { ref = sample; continue; }

          const tag = `dpr ${dpr} zoom ${zoom} offset (${ox}, ${oy}) ${state} vs placeholder`;
          for (const which of ['input', 'frame']) {
            const a = ref[which], b = sample[which];
            const d = { x: b.x - a.x, y: b.y - a.y, width: b.width - a.width, height: b.height - a.height };
            const moved = Object.entries(d).filter(([, v]) => Math.abs(v) > tolerance);
            if (moved.length) failures.push(`${tag}: ${which} box changed ${moved.map(([k, v]) => `${k} ${fmt(v)}px`).join(', ')}`);
          }
          if (!ref.ink || !ink) {
            if (!ref.ink !== !ink) failures.push(`${tag}: ink in one state only (placeholder ${ref.ink ? 'drawn' : 'blank'}, ${state} ${ink ? 'drawn' : 'blank'})`);
            continue;
          }
          const dy = ink.centerY - ref.ink.centerY, dx = ink.centerX - ref.ink.centerX;
          if (Math.abs(dy) > tolerance) failures.push(`${tag}: text moved ${fmt(dy)}px vertically (+ is down)`);
          if (Math.abs(dx) > tolerance) failures.push(`${tag}: text moved ${fmt(dx)}px horizontally`);
          // Edges snap to the device pixel grid: allow one device pixel each side.
          const dh = (ink.bottom - ink.top) - (ref.ink.bottom - ref.ink.top);
          if (Math.abs(dh) > tolerance + 2 / dpr) failures.push(`${tag}: text height changed ${fmt(dh)}px (font-size, line-height or font differs)`);
        }
      }
    }
  } finally {
    await page.locator('[data-fs-frame]').evaluate((f, s) => {
      f.style.transform = s.transform; f.style.transformOrigin = s.origin;
      f.removeAttribute('data-fs-frame');
    }, setup.saved).catch(() => {});
    await input.evaluate((el) => { el.removeAttribute('data-fs-check'); el.blur(); }).catch(() => {});
  }
  const report = failures.length
    ? `focus-shift: ${failures.length} failure(s)\n${failures.join('\n')}`
    : `focus-shift: ok (${samples.length} samples)`;
  return { samples, failures, report };
}

async function setState(page, input, state, text, focusBy) {
  const value = state === 'text' || state === 'focusedText' ? text : '';
  await input.evaluate((el) => el.blur());
  await input.fill(value);            // focuses; blurred again below for the unfocused states
  await input.evaluate((el, v) => {
    // A cleared contenteditable can keep a <br>, which defeats :empty placeholders.
    if (el.isContentEditable && v === '' && el.innerHTML !== '') {
      el.textContent = '';
      el.dispatchEvent(new InputEvent('input', { bubbles: true, inputType: 'deleteContentBackward' }));
    }
    el.blur();
  }, value);
  await page.mouse.move(0, 0);        // no :hover on the input in any state
  if (state === 'focusedText' || state === 'focusedEmpty') {
    if (focusBy === 'click') await input.click();
    else await input.focus();
    await page.mouse.move(0, 0);
    // Collapse any selection to the end, so no highlight band is drawn.
    await input.evaluate((el) => {
      if ('selectionStart' in el && typeof el.value === 'string') {
        el.setSelectionRange(el.value.length, el.value.length);
      } else {
        const sel = getSelection(); sel.selectAllChildren(el); sel.collapseToEnd();
      }
    });
  }
  // Two frames, so focus styles and layout have landed.
  await page.evaluate(() => new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r))));
}

function shot(page, clip) {
  // animations: 'disabled' finishes CSS transitions, so a 150ms border
  // transition on :focus is measured at its end state.
  return page.screenshot({ clip, animations: 'disabled', caret: 'hide', scale: 'device' });
}

/** Diffs two PNG screenshots in the page. Returns pixel edges and the weighted centroid, or null. */
async function diffInk(page, a, b, threshold = 24, noise = 8) {
  return page.evaluate(async ({ a, b, threshold, noise }) => {
    const load = async (b64) => {
      const bytes = Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
      const bmp = await createImageBitmap(new Blob([bytes], { type: 'image/png' }));
      const c = new OffscreenCanvas(bmp.width, bmp.height);
      const g = c.getContext('2d');
      g.drawImage(bmp, 0, 0);
      return g.getImageData(0, 0, bmp.width, bmp.height);
    };
    const [ia, ib] = [await load(a), await load(b)];
    if (ia.width !== ib.width || ia.height !== ib.height) return null;
    let top = Infinity, bottom = -1, left = Infinity, right = -1, sum = 0, sx = 0, sy = 0;
    for (let y = 0; y < ia.height; y++) {
      for (let x = 0; x < ia.width; x++) {
        const i = (y * ia.width + x) * 4;
        const w = Math.max(Math.abs(ia.data[i] - ib.data[i]), Math.abs(ia.data[i + 1] - ib.data[i + 1]),
          Math.abs(ia.data[i + 2] - ib.data[i + 2]), Math.abs(ia.data[i + 3] - ib.data[i + 3]));
        if (w > threshold) { top = Math.min(top, y); bottom = Math.max(bottom, y); left = Math.min(left, x); right = Math.max(right, x); }
        if (w > noise) { sum += w; sx += w * (x + 0.5); sy += w * (y + 0.5); }
      }
    }
    if (bottom < 0 || sum === 0) return null;
    return { top, bottom: bottom + 1, left, right: right + 1, centerX: sx / sum, centerY: sy / sum };
  }, { a: a.toString('base64'), b: b.toString('base64'), threshold, noise });
}
