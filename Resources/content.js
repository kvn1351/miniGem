(() => {
  'use strict';

  const storagePrefix = 'gemini-refined:';
  function GM_getValue(key, fallback) {
    try {
      const value = localStorage.getItem(`${storagePrefix}${key}`);
      return value === null ? fallback : JSON.parse(value);
    } catch {
      return fallback;
    }
  }
  function GM_setValue(key, value) {
    localStorage.setItem(`${storagePrefix}${key}`, JSON.stringify(value));
  }
// Liquid glass effects based on https://liquidglass.dev/ (MIT license).


  // Shared spacing applies to both Gemini's native and themed code blocks.
  const pageStyle = document.createElement('style');
  pageStyle.textContent = `
    .cdk-overlay-pane gem-menu[role="menu"] gem-menu-item:focus-visible {
      outline: none !important;
    }
    message-content .markdown-main-panel ul {
      list-style: none !important;
      padding-left: 0 !important;
    }
    message-content .markdown-main-panel ul ul { padding-left: 12px !important; }
    message-content .markdown-main-panel ul li {
      list-style: none !important;
      padding-left: 14px !important;
    }
    message-content .markdown-main-panel ul li::before {
      content: '' !important;
      position: absolute !important;
      left: 0 !important;
      top: .6em !important;
      width: 5px !important;
      height: 5px !important;
      border-radius: 50% !important;
      background: color-mix(in srgb, var(--gem-sys-color--on-surface, #1f1f1f) 55%, var(--gem-sys-color--surface, #fff)) !important;
      border: 0 !important;
      mask: none !important;
      -webkit-mask: none !important;
    }
    message-content .markdown-main-panel ul li::marker { content: '' !important; }
    .source-inline-chip-container button {
      opacity: .5 !important;
      transition: opacity .15s ease !important;
    }
    .source-inline-chip-container:hover button,
    .source-inline-chip-container:focus-within button,
    .source-inline-chip-container button:hover,
    .source-inline-chip-container button:focus-visible {
      opacity: 1 !important;
    }
    hallucination-disclaimer:has([data-test-id="footer-privacy-notice-link"]) {
      display: block !important;
      height: 16px !important;
    }
    hallucination-disclaimer .capabilities-disclaimer:has([data-test-id="footer-privacy-notice-link"]) {
      display: none;
    }
    message-content code-block {
      display: block;
      width: 96%;
      max-width: 96%;
      margin: 16px auto !important;
    }
    user-query .user-query-bubble-with-background {
      padding: 10px 16px !important;
      border-radius: 18px !important;
      border: 0 !important;
      background: color-mix(in srgb, var(--gem-sys-color--on-surface, #1f1f1f) 7%, var(--bard-color-remy-surface, #faf9f9)) !important;
    }
    user-query .user-query-bubble-with-background:has(.luminous-toggle-container) {
      padding-bottom: 34px !important;
    }
    user-query .luminous-toggle-container {
      right: 7px !important; bottom: -8px !important; width: 28px !important; height: 24px !important;
    }
    user-query .luminous-expand-fade { display: none !important; }
    user-query .luminous-toggle-container button.luminous-toggle-button {
      position: static !important; width: 28px !important; height: 24px !important;
      min-width: 0 !important; padding: 0 !important; border-radius: 6px !important;
      background: transparent !important; color: var(--gem-sys-color--on-surface-variant, #444746) !important;
    }
    user-query .luminous-toggle-container .luminous-toggle-pill {
      width: 28px !important; height: 24px !important; background: transparent !important; box-shadow: none !important;
    }
    user-query .luminous-toggle-container button.luminous-toggle-button:hover {
      background: color-mix(in srgb, var(--gem-sys-color--on-surface, #1f1f1f) 9%, transparent) !important;
    }
    user-query .luminous-toggle-container button.luminous-toggle-button mat-icon {
      font-size: 17px !important; width: 17px !important; height: 17px !important;
    }
    message-content .table-footer .overflow-menu-button,
    message-content .table-footer .overflow-menu-button button,
    message-content .table-footer .overflow-menu-button .mat-mdc-button-persistent-ripple::before {
      background: transparent !important;
      box-shadow: none !important;
    }
    model-response message-actions .buttons-container-v2 gem-icon-button,
    message-content code-block .code-block-decoration .buttons gem-icon-button {
      opacity: .58;
      transition: opacity .15s ease;
    }
    model-response message-actions .buttons-container-v2 gem-icon-button:hover,
    model-response message-actions .buttons-container-v2 gem-icon-button:focus-within,
    message-content code-block .code-block-decoration .buttons gem-icon-button:hover,
    message-content code-block .code-block-decoration .buttons gem-icon-button:focus-within {
      opacity: 1;
    }
    model-response message-actions .buttons-container-v2 gem-icon-button mat-icon {
      font-size: 18px !important;
      width: 18px !important;
      height: 18px !important;
    }
    input-container back-to-bottom-fab.back-to-bottom-fab {
      bottom: calc(100% - 10px) !important;
      width: 30px !important;
      height: 20px !important;
    }
    input-container back-to-bottom-fab button.back-to-bottom-fab {
      width: 30px !important;
      height: 20px !important;
      min-width: 0 !important;
      border-radius: 999px !important;
      background: color-mix(in srgb, var(--gem-sys-color--surface, #fff) 78%, transparent) !important;
      backdrop-filter: blur(16px) saturate(140%);
      -webkit-backdrop-filter: blur(16px) saturate(140%);
      box-shadow: 0 1px 5px rgba(0,0,0,.12) !important;
    }
    input-container back-to-bottom-fab button.back-to-bottom-fab.visible { opacity: .88 !important; }
    input-container back-to-bottom-fab button.back-to-bottom-fab.visible:hover,
    input-container back-to-bottom-fab button.back-to-bottom-fab.visible:focus-visible { opacity: 1 !important; }
    input-container back-to-bottom-fab button mat-icon { font-size: 15px !important; width: 15px !important; height: 15px !important; }
    .desktop-settings-menu [data-gemini-refined-settings-item] .mat-mdc-menu-item-text {
      display: flex;
      align-items: center;
      width: 100%;
    }
    .desktop-settings-menu [data-gemini-refined-settings-item] .gr-settings-icon,
    [data-gemini-refined-settings-item].gr-gem-menu-item .gr-settings-icon {
      display: inline-flex;
      align-items: center;
      justify-content: center;
      width: 20px;
      height: 20px;
      margin-right: 8px;
      flex-shrink: 0;
      color: var(--gem-sys-color--on-surface, currentColor);
    }
    .desktop-settings-menu [data-gemini-refined-settings-item] .menu-entry-with-badge {
      display: flex;
      align-items: center;
      gap: 8px;
    }
    [data-gemini-refined-settings-item].gr-gem-menu-item {
      box-sizing: border-box;
      display: flex;
      align-items: center;
      width: 100%;
      min-height: 36px;
      margin: 0;
      padding: 8px;
      border: 0;
      border-radius: 12px;
      background: transparent;
      color: var(--gem-sys-color--on-surface, inherit);
      font: 400 14px/20px "Google Sans Flex", "Google Sans Text", "Google Sans", "Helvetica Neue", sans-serif;
      text-align: left;
      cursor: pointer;
    }
    [data-gemini-refined-settings-item].gr-gem-menu-item .gr-settings-icon {
      margin-right: 12px;
    }
    [data-gemini-refined-settings-item].gr-gem-menu-item:hover,
    [data-gemini-refined-settings-item].gr-gem-menu-item:focus-visible {
      background: color-mix(in srgb, var(--gem-sys-color--on-surface, #1f1f1f) 8%, transparent);
      outline: none;
    }
    #gemini-refined-higher-limits {
      position: fixed;
      right: 16px;
      bottom: 16px;
      z-index: 900;
      font: 400 12px/1.45 "Google Sans Flex", "Google Sans Text", "Google Sans", sans-serif;
    }
    #gemini-refined-higher-limits .hl-badge {
      display: inline-flex;
      align-items: center;
      justify-content: center;
      width: 28px;
      height: 28px;
      padding: 0;
      border: 1px solid color-mix(in srgb, var(--gem-sys-color--on-surface, #1f1f1f) 10%, transparent);
      border-radius: 999px;
      background: var(--gem-sys-color--surface-container-high, #f0f4f9);
      box-shadow: 0 2px 8px rgba(0,0,0,.14);
      font-size: 14px;
      line-height: 1;
      opacity: .8;
      cursor: default;
      transition: opacity .15s ease, transform .15s ease;
    }
    #gemini-refined-higher-limits:hover .hl-badge,
    #gemini-refined-higher-limits:focus-within .hl-badge {
      opacity: 1;
      transform: scale(1.06);
    }
    #gemini-refined-higher-limits .hl-badge:focus-visible {
      outline: 2px solid var(--gem-sys-color--primary, #0b57d0);
      outline-offset: 2px;
    }
    #gemini-refined-higher-limits .hl-card {
      position: absolute;
      right: 0;
      bottom: calc(100% + 10px);
      width: max-content;
      max-width: min(260px, calc(100vw - 32px));
      padding: 10px 12px;
      border: 1px solid color-mix(in srgb, var(--gem-sys-color--on-surface, #1f1f1f) 10%, transparent);
      border-radius: 14px;
      background: var(--gem-sys-color--surface-container-high, #f0f4f9);
      color: var(--gem-sys-color--on-surface, #1f1f1f);
      box-shadow: 0 6px 20px rgba(0,0,0,.18);
      opacity: 0;
      visibility: hidden;
      pointer-events: none;
      transform: translateY(4px);
      transition: opacity .15s ease, transform .15s ease, visibility .15s ease;
    }
    #gemini-refined-higher-limits:hover .hl-card,
    #gemini-refined-higher-limits:focus-within .hl-card {
      opacity: 1;
      visibility: visible;
      transform: translateY(0);
    }
    #gemini-refined-higher-limits .hl-title {
      margin: 0 0 3px;
      font-size: 13px;
      font-weight: 500;
      color: var(--gem-sys-color--on-surface, #1f1f1f);
    }
    #gemini-refined-higher-limits .hl-body {
      margin: 0;
      color: var(--gem-sys-color--on-surface-variant, #444746);
    }
  `;
  document.head.append(pageStyle);

/*
 * liquid-glass.js v1.0.0, https://liquidglass.dev/ — Copyright (c) 2026 gentpan
 * MIT License
 * Permission is hereby granted, free of charge, to any person obtaining a copy
 * of this software and associated documentation files (the "Software"), to deal
 * in the Software without restriction, including without limitation the rights
 * to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
 * copies of the Software, and to permit persons to whom the Software is
 * furnished to do so, subject to the following conditions:
 * The above copyright notice and this permission notice shall be included in all
 * copies or substantial portions of the Software.
 * THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
 * IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
 * FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
 * AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
 * LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
 * OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
 * SOFTWARE.
 */
  const createLiquidGlass = (() => {
/**
 * liquid-glass.js v1.0.0 — refractive "liquid glass" for the web that renders the same in Chromium,
 * WebKit (Safari, every iOS browser) and Gecko (Firefox).
 *
 * The glass bends the element's OWN rendered pixels with an SVG feDisplacementMap referenced from
 * CSS `filter: url(#…)`. `backdrop-filter: url(#…)` would be simpler but only Chromium renders it,
 * so it is offered only as an opt-in enhancement (mode: 'backdrop').
 *
 * The displacement map is a small PNG generated at runtime from the lens shape: red/green hold the
 * horizontal/vertical bend, blue holds the rim highlight, alpha is the lens coverage. Outside the lens
 * the source passes through untouched, so text stays crisp, selectable and clickable.
 *
 * No dependencies. ES module.
 */

const NS = 'http://www.w3.org/2000/svg';
const XLINK = 'http://www.w3.org/1999/xlink';
const NEUTRAL = 128;
const MAP_CACHE_SIZE = 48;

const DEFAULTS = Object.freeze({
  // Lens rectangle in CSS px, relative to the filtered element's border box.
  x: 0,
  y: 0,
  width: 120,
  height: 64,
  radius: 32,
  // Optics.
  refraction: 18, // maximum bend at the rim, CSS px
  bezel: 0.6, // curved rim width as a fraction of the lens half-size (min side); 1 = full dome
  curvature: 4, // rim profile exponent: 2 = circular, 4 = squircle-like, higher = steeper rim
  ior: 1.5, // index of refraction; shapes how quickly the bend fades from the rim inward
  invert: false, // false = convex lens (magnifies), true = concave (content pushed outward)
  chroma: 0.12, // colour fringe; blue bends (1 + chroma)x as far as red. 0 skips the extra passes
  blur: 0, // frost, CSS px
  specular: 0.45, // rim highlight 0..1. 0 skips the pass
  specularWidth: 2, // rim highlight width, CSS px
  lightAngle: -120, // degrees; 0 = light from the right, -90 = from the top. The lit rim is brightest, the far rim reflects dimly
  mapScale: 0, // map pixels per CSS px; 0 = devicePixelRatio capped at 2
});

// Keys that change the displacement map itself. Everything else (position, strength) is a cheap
// attribute update on an existing filter.
const MAP_KEYS = ['width', 'height', 'radius', 'bezel', 'curvature', 'ior', 'invert', 'specular', 'specularWidth', 'lightAngle'];

const engine = detectEngine();

function detectEngine() {
  if (typeof navigator === 'undefined') return 'unknown';
  const brands = navigator.userAgentData?.brands;
  if (brands?.some((b) => /Chromium/.test(b.brand))) return 'blink';
  const ua = navigator.userAgent;
  if (/Firefox\//.test(ua)) return 'gecko';
  // Every iOS browser is WebKit; their UAs carry CriOS/FxiOS rather than Chrome/Firefox.
  if (/AppleWebKit\//.test(ua) && !/Chrome\/|Chromium\/|Edg\//.test(ua)) return 'webkit';
  return /Chrome\//.test(ua) ? 'blink' : 'unknown';
}

/* ------------------------------------------------------------------------------------------------ */
/* Displacement map                                                                                   */
/* ------------------------------------------------------------------------------------------------ */

const profileCache = new Map();

// Normalised bend m(s) for s = (distance from rim) / bezel in [0, 1], tabulated once per optics.
// The glass surface height is h(s) = (1 - (1 - s)^k)^(1/k). A vertical ray hitting a surface tilted
// by theta refracts to asin(sin(theta) / ior); the lateral offset grows with tan(theta - refracted).
function profileTable(curvature, ior) {
  const key = `${curvature}|${ior}`;
  let table = profileCache.get(key);
  if (table) return table;
  const N = 512;
  table = new Float32Array(N + 1);
  let max = 0;
  for (let i = 0; i <= N; i++) {
    const s = Math.min(i / N, 1 - 1e-6);
    const a = Math.pow(1 - s, curvature);
    const slope = Math.pow(1 - s, curvature - 1) * Math.pow(Math.max(1 - a, 1e-9), 1 / curvature - 1);
    const theta = Math.atan(slope);
    const refracted = Math.asin(Math.sin(theta) / ior);
    const bend = Math.tan(theta - refracted);
    table[i] = bend;
    if (bend > max) max = bend;
  }
  for (let i = 0; i <= N; i++) table[i] /= max || 1;
  table[N] = 0;
  profileCache.set(key, table);
  return table;
}

/**
 * Paint the displacement map for a lens into a canvas.
 * Returns { canvas, width, height, scale } — usable by the SVG path (as a data URL) and by WebGL
 * (as a texture), so both renderers share one optical model.
 */
function renderLensMap(options = {}, scale = 1) {
  const p = { ...DEFAULTS, ...options };
  const w = Math.max(2, Math.round(p.width * scale));
  const h = Math.max(2, Math.round(p.height * scale));
  const canvas = document.createElement('canvas');
  canvas.width = w;
  canvas.height = h;
  const ctx = canvas.getContext('2d');
  const image = ctx.createImageData(w, h);
  const px = image.data;

  const sx = p.width / w; // CSS px per map pixel (x); equals 1 / scale up to rounding
  const sy = p.height / h;
  const hw = p.width / 2;
  const hh = p.height / 2;
  const r = Math.max(0, Math.min(p.radius, hw, hh));
  const bezel = Math.max(0.5, p.bezel * Math.min(hw, hh));
  const table = profileTable(p.curvature, p.ior);
  const N = table.length - 1;
  const rimWidth = Math.max(0.5, p.specularWidth);
  const aa = Math.max(sx, sy); // one map pixel of anti-aliasing at the rim
  const angle = (p.lightAngle * Math.PI) / 180;
  const lx = Math.cos(angle);
  const ly = Math.sin(angle);
  const dir = p.invert ? -1 : 1;

  // The rounded rectangle is symmetric in both axes: compute the top-left quadrant only and mirror
  // it, flipping the sign of the x bend across the vertical axis and of the y bend across the
  // horizontal axis. This keeps per-frame regeneration (squish, resize) inside the frame budget.
  const qw = Math.ceil(w / 2);
  const qh = Math.ceil(h / 2);
  for (let j = 0; j < qh; j++) {
    const y = (j + 0.5) * sy - hh; // <= 0
    for (let i = 0; i < qw; i++) {
      const x = (i + 0.5) * sx - hw; // <= 0
      // Signed distance to the rounded rectangle, evaluated on |p|.
      const qx = -x - (hw - r);
      const qy = -y - (hh - r);
      const ox = Math.max(qx, 0);
      const oy = Math.max(qy, 0);
      const corner = Math.hypot(ox, oy);
      const dist = corner + Math.min(Math.max(qx, qy), 0) - r; // < 0 inside
      const alpha = Math.min(1, Math.max(0, 0.5 - dist / aa));
      if (alpha <= 0) continue; // transparent: composited over neutral grey in the filter

      // Outward normal on |p| (points away from the centre).
      let nx;
      let ny;
      if (qx > 0 && qy > 0) {
        nx = ox / corner;
        ny = oy / corner;
      } else if (qx > qy) {
        nx = 1;
        ny = 0;
      } else {
        nx = 0;
        ny = 1;
      }

      const inset = Math.max(0, -dist);
      const s = inset / bezel;
      const m = s >= 1 ? 0 : table[Math.min(N, Math.round(s * N))];
      // Convex glass samples from further inside (towards the centre) near the rim.
      const bx = Math.round(127 * m * nx * dir);
      const by = Math.round(127 * m * ny * dir);

      // Rim highlight: a crisp line plus a softer inner glow, brightest where the rim faces the
      // light, with a dimmer reflection on the far side.
      const crisp = Math.max(0, 1 - inset / rimWidth);
      const glow = Math.max(0, 1 - inset / (rimWidth * 5));
      const rim = p.specular * (crisp * crisp + 0.3 * glow * glow);
      const a = Math.round(alpha * 255);

      const i2 = w - 1 - i;
      const j2 = h - 1 - j;
      // top-left: outward normal (-nx, -ny); sample towards +x/+y (inward)
      write(px, (j * w + i) * 4, NEUTRAL + bx, NEUTRAL + by, rimLight(rim, -nx * lx - ny * ly), a);
      if (i2 !== i) write(px, (j * w + i2) * 4, NEUTRAL - bx, NEUTRAL + by, rimLight(rim, nx * lx - ny * ly), a);
      if (j2 !== j) write(px, (j2 * w + i) * 4, NEUTRAL + bx, NEUTRAL - by, rimLight(rim, -nx * lx + ny * ly), a);
      if (i2 !== i && j2 !== j) write(px, (j2 * w + i2) * 4, NEUTRAL - bx, NEUTRAL - by, rimLight(rim, nx * lx + ny * ly), a);
    }
  }
  ctx.putImageData(image, 0, 0);
  return { canvas, width: w, height: h, scale };
}

// Blue channel for a rim pixel: `facing` is n·L for its outward normal.
function rimLight(rim, facing) {
  const shade = 0.12 + 0.88 * (facing > 0 ? facing : -0.4 * facing);
  return NEUTRAL + Math.round(127 * Math.min(1, rim * shade));
}

function write(px, o, r, g, b, a) {
  px[o] = r;
  px[o + 1] = g;
  px[o + 2] = b;
  px[o + 3] = a;
}

const mapCache = new Map();

function mapKeyOf(p, scale) {
  return MAP_KEYS.map((k) => p[k]).join('|') + '|' + scale;
}

// Returns { key, url, decoded, ready }. The PNG is decoded through an <img> before the filter uses
// it: feImage loads data URLs asynchronously, and WebKit caches whatever the filter produced while
// the image was still missing (an empty result) until the filter id changes.
function lensMap(p, scale, key) {
  let entry = mapCache.get(key);
  if (entry) {
    mapCache.delete(key); // refresh LRU position
  } else {
    const url = renderLensMap(p, scale).canvas.toDataURL('image/png');
    entry = { key, url, decoded: false, ready: null };
    const img = new Image();
    img.src = url;
    entry.ready = img
      .decode()
      .catch(() => {})
      .then(() => {
        entry.decoded = true;
      });
    if (mapCache.size >= MAP_CACHE_SIZE) mapCache.delete(mapCache.keys().next().value);
  }
  mapCache.set(key, entry);
  return entry;
}

/* ------------------------------------------------------------------------------------------------ */
/* SVG filter                                                                                         */
/* ------------------------------------------------------------------------------------------------ */

let svgRoot = null;

function defsNode() {
  if (svgRoot?.isConnected) return svgRoot.firstChild;
  svgRoot = document.createElementNS(NS, 'svg');
  svgRoot.setAttribute('aria-hidden', 'true');
  svgRoot.setAttribute('width', '0');
  svgRoot.setAttribute('height', '0');
  // Not display:none — filters inside a display:none <svg> stop resolving in some engines.
  svgRoot.style.cssText = 'position:absolute;width:0;height:0;overflow:hidden;pointer-events:none';
  svgRoot.appendChild(document.createElementNS(NS, 'defs'));
  document.body.appendChild(svgRoot);
  return svgRoot.firstChild;
}

function node(name, attrs) {
  const n = document.createElementNS(NS, name);
  for (const k in attrs) n.setAttribute(k, attrs[k]);
  return n;
}

const CHANNELS = [
  '1 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 1 0',
  '0 0 0 0 0  0 1 0 0 0  0 0 0 0 0  0 0 0 1 0',
  '0 0 0 0 0  0 0 0 0 0  0 0 1 0 0  0 0 0 1 0',
];

// Filter graph (all coordinates are fractions of the element box — see bendScale):
//   map        = lens PNG over neutral grey (128 = no bend), only inside the lens rect
//   bend       = map with R/G squeezed towards 128 where the engine scales x and y differently
//   refracted  = feDisplacementMap(source, bend)           (x3 with per-channel scale when chroma > 0)
//   lit        = refracted + white * (2 * map.b - 1)        (rim highlight from the blue channel)
//   result     = (lit IN lensShape) OVER (source OUT lensShape)
function buildGraph(filter, p) {
  filter.replaceChildren();
  const lensRect = [];
  const add = (name, attrs, inLens) => {
    const n = node(name, attrs);
    filter.appendChild(n);
    if (inLens) lensRect.push(n);
    return n;
  };

  add('feFlood', { 'flood-color': 'rgb(128,128,128)', 'flood-opacity': '1', result: 'neutral' }, true);
  const image = add('feImage', { preserveAspectRatio: 'none', result: 'lensShape' }, true);
  add('feComposite', { in: 'lensShape', in2: 'neutral', operator: 'over', result: 'map' }, true);
  const aspect = engine === 'webkit' ? add('feColorMatrix', { in: 'map', type: 'matrix', result: 'bend' }, true) : null;
  const bendMap = aspect ? 'bend' : 'map';

  let source = 'SourceGraphic';
  let blur = null;
  if (p.blur > 0) {
    blur = add('feGaussianBlur', { in: 'SourceGraphic', result: 'frosted' });
    source = 'frosted';
  }

  const displace = [];
  if (p.chroma > 0) {
    CHANNELS.forEach((values, i) => {
      displace.push(add('feDisplacementMap', { in: source, in2: bendMap, xChannelSelector: 'R', yChannelSelector: 'G' }, true));
      add('feColorMatrix', { type: 'matrix', values, result: `ch${i}` }, true);
    });
    // Premultiplied sum: exact for opaque content, which is why the glass surface needs a background.
    add('feComposite', { in: 'ch0', in2: 'ch1', operator: 'arithmetic', k1: 0, k2: 1, k3: 1, k4: 0, result: 'rg' }, true);
    add('feComposite', { in: 'rg', in2: 'ch2', operator: 'arithmetic', k1: 0, k2: 1, k3: 1, k4: 0, result: 'refracted' }, true);
  } else {
    displace.push(
      add('feDisplacementMap', { in: source, in2: bendMap, xChannelSelector: 'R', yChannelSelector: 'G', result: 'refracted' }, true),
    );
  }

  let lit = 'refracted';
  if (p.specular > 0) {
    add('feColorMatrix', { in: 'map', type: 'matrix', values: `0 0 0 0 1  0 0 0 0 1  0 0 0 0 1  0 0 2 0 ${-(2 * NEUTRAL) / 255}`, result: 'rim' }, true);
    add('feComposite', { in: 'rim', in2: 'refracted', operator: 'arithmetic', k1: 0, k2: 1, k3: 1, k4: 0, result: 'lit' }, true);
    lit = 'lit';
  }

  add('feComposite', { in: lit, in2: 'lensShape', operator: 'in', result: 'lens' }, true);
  add('feComposite', { in: 'SourceGraphic', in2: 'lensShape', operator: 'out', result: 'outside' });
  add('feComposite', { in: 'lens', in2: 'outside', operator: 'over' });
  return { image, aspect, blur, displace, lensRect };
}

// With primitiveUnits="objectBoundingBox" (the only units WebKit renders — userSpaceOnUse turns the
// whole element blank), feDisplacementMap's `scale` is a fraction of the box, and each engine turns
// it into pixels differently (measured):
//   Blink:  x and y both use width
//   WebKit: x uses width, y uses height
//   Gecko:  x and y both use sqrt((w^2 + h^2) / 2)
// Returns the `scale` that bends `px` pixels on both axes, plus per-axis factors (<= 1) that squeeze
// the map's R/G channels where the engine would otherwise over-bend one axis.
function bendScale(px, w, h) {
  if (engine === 'webkit') {
    const m = Math.min(w, h);
    return { scale: (2 * px) / m, kx: m / w, ky: m / h };
  }
  if (engine === 'gecko') return { scale: (2 * px) / Math.sqrt((w * w + h * h) / 2), kx: 1, ky: 1 };
  return { scale: (2 * px) / w, kx: 1, ky: 1 };
}

function setRect(n, x, y, w, h) {
  n.setAttribute('x', x);
  n.setAttribute('y', y);
  n.setAttribute('width', w);
  n.setAttribute('height', h);
}

/* ------------------------------------------------------------------------------------------------ */
/* Controller                                                                                         */
/* ------------------------------------------------------------------------------------------------ */

let uid = 0;

/**
 * Put a glass lens on `target`.
 *
 * mode 'content' (default): bends target's own pixels. Works everywhere. Put the thing to refract
 *   INSIDE target (or a decorative copy of it — see references/patterns.md).
 * mode 'backdrop': bends what is behind target via `backdrop-filter: url()`. Chromium only; other
 *   engines get `fallback` (a plain CSS backdrop-filter) instead.
 *
 * Options: everything in DEFAULTS, plus
 *   fit: true       lens follows target's own size (x = y = 0, width/height = border box)
 *   clip: true      clip target to the lens shape (overlay-copy pattern)
 *   fallback: str   backdrop-filter used by mode 'backdrop' outside Chromium
 *   sync: true      apply updates immediately instead of on the next animation frame
 *   hidden: true    no lens at all (filter removed; with clip, the element is clipped away).
 *                   Toggle with update({ hidden }) — e.g. a magnifier when the pointer leaves
 *
 * Lens coordinates are CSS px relative to target's border box; they are converted to fractions of
 * that box internally, and the filter output is clipped to it.
 */
function createGlass(target, options = {}) {
  const base = `lg${++uid}`;
  const mode = options.mode ?? 'content';
  const fallback = options.fallback ?? 'blur(12px) saturate(1.6)';
  const p = { ...DEFAULTS, ...pick(options) };
  const flags = { fit: !!options.fit, clip: !!options.clip, sync: !!options.sync, hidden: !!options.hidden };
  const useBackdropURL = mode === 'backdrop' && engine === 'blink';
  const active = mode !== 'backdrop' || useBackdropURL;

  if (!active) {
    target.style.backdropFilter = fallback;
    target.style.webkitBackdropFilter = fallback;
  }

  const filter = node('filter', {
    filterUnits: 'objectBoundingBox',
    x: 0,
    y: 0,
    width: 1,
    height: 1,
    primitiveUnits: 'objectBoundingBox',
    // sRGB keeps 128 meaning "no bend"; the default linearRGB would shift every pixel.
    'color-interpolation-filters': 'sRGB',
  });
  if (active) defsNode().appendChild(filter);

  let graph = null;
  let structure = '';
  let wanted = ''; // key of the newest map requested
  let requested = 0; // request counter, so a slow decode never replaces a newer map
  let shown = { key: '', seq: -1 }; // map currently referenced by feImage
  let version = 0;
  let frame = 0;
  let settleTimers = [];
  let destroyed = false;
  let box = { width: target.offsetWidth, height: target.offsetHeight };

  // Filter coordinates are fractions of the element box, so every resize has to re-flush.
  const observer = active
    ? new ResizeObserver(() => {
        box = { width: target.offsetWidth, height: target.offsetHeight };
        schedule();
      })
    : null;
  observer?.observe(target);

  // Re-issue the filter id shortly after a map swap: WebKit loads its own copy of the data URL and
  // does not repaint the filter when that load lands.
  function settle() {
    settleTimers.forEach(clearTimeout);
    settleTimers = [60, 250].map((ms) => setTimeout(schedule, ms));
  }

  function show(entry, seq) {
    if (seq <= shown.seq || !graph) return false;
    graph.image.setAttribute('href', entry.url);
    graph.image.setAttributeNS(XLINK, 'xlink:href', entry.url);
    shown = { key: entry.key, seq };
    settle();
    return true;
  }

  function flush() {
    frame = 0;
    if (destroyed || !active) return;
    if (flags.hidden) {
      if (useBackdropURL) target.style.backdropFilter = '';
      else target.style.filter = '';
      if (flags.clip) target.style.clipPath = 'inset(50%)';
      return;
    }
    const W = box.width;
    const H = box.height;
    if (W < 1 || H < 1) return; // not laid out yet; the ResizeObserver will call back
    if (flags.fit) {
      p.x = 0;
      p.y = 0;
      p.width = W;
      p.height = H;
    }
    if (p.width < 1 || p.height < 1) return;

    const s = `${p.chroma > 0}|${p.blur > 0}|${p.specular > 0}`;
    if (s !== structure) {
      graph = buildGraph(filter, p);
      structure = s;
      shown = { key: '', seq: -1 };
      wanted = '';
    }

    const dpr = window.devicePixelRatio || 1;
    const scale = p.mapScale > 0 ? p.mapScale : Math.min(dpr, 2);
    // Snap the lens to device pixels: fractional sub-regions shimmer while the lens moves.
    const snap = (v) => Math.round(v * dpr) / dpr;
    const x = snap(p.x);
    const y = snap(p.y);
    const w = snap(p.width);
    const h = snap(p.height);

    const key = mapKeyOf(p, scale);
    if (wanted !== key) {
      wanted = key;
      const entry = lensMap(p, scale, key);
      const seq = ++requested;
      if (entry.decoded) show(entry, seq);
      // While a squish animation requests a new map every frame, show the newest map that has
      // finished decoding (stretched to the current rect) instead of waiting for the latest one.
      else entry.ready.then(() => !destroyed && show(entry, seq) && schedule());
    }
    if (flags.clip) {
      const r = Math.min(p.radius, w / 2, h / 2);
      target.style.clipPath = `inset(${y}px ${W - x - w}px ${H - y - h}px ${x}px round ${r}px)`;
    }
    if (!shown.key) return; // first map not ready yet: leave the element unfiltered

    for (const n of graph.lensRect) setRect(n, x / W, y / H, w / W, h / H);
    const { scale: k, kx, ky } = bendScale(p.refraction, W, H);
    const scales = graph.displace.length === 3 ? [k, k * (1 + p.chroma / 2), k * (1 + p.chroma)] : [k];
    graph.displace.forEach((n, i) => n.setAttribute('scale', scales[i]));
    if (graph.aspect) {
      graph.aspect.setAttribute('values', `${kx} 0 0 0 ${(1 - kx) / 2}  0 ${ky} 0 0 ${(1 - ky) / 2}  0 0 1 0 0  0 0 0 1 0`);
    }
    if (graph.blur) {
      graph.blur.setAttribute('stdDeviation', `${p.blur / W} ${p.blur / H}`);
      const pad = Math.ceil(p.refraction * (1 + p.chroma) + 3 * p.blur);
      setRect(graph.blur, (x - pad) / W, (y - pad) / H, (w + 2 * pad) / W, (h + 2 * pad) / H);
    }

    // WebKit caches filter output per filter id and keeps serving it after the graph changes;
    // a fresh id on every update forces it to re-read.
    filter.id = `${base}-v${++version}`;
    const ref = `url(#${filter.id})`;
    if (useBackdropURL) target.style.backdropFilter = ref;
    else target.style.filter = ref;
  }

  function schedule() {
    if (flags.sync) flush();
    else if (!frame) frame = requestAnimationFrame(flush);
  }

  schedule();

  return {
    /** Merge new lens geometry / optics. Moving the lens never regenerates the map. */
    update(next = {}) {
      const changes = pick(next);
      const hidden = next.hidden === undefined ? flags.hidden : !!next.hidden;
      // Skip no-op updates: every flush re-issues the filter id, which repaints the glass.
      if (hidden === flags.hidden && Object.keys(changes).every((k) => changes[k] === p[k])) return;
      Object.assign(p, changes);
      flags.hidden = hidden;
      schedule();
    },
    /** Apply pending changes now (e.g. before measuring or taking a screenshot). */
    flush() {
      if (frame) cancelAnimationFrame(frame);
      flush();
    },
    get params() {
      return { ...p };
    },
    get filterId() {
      return filter.id;
    },
    destroy() {
      destroyed = true;
      if (frame) cancelAnimationFrame(frame);
      settleTimers.forEach(clearTimeout);
      observer?.disconnect();
      filter.remove();
      target.style.filter = '';
      target.style.backdropFilter = '';
      target.style.webkitBackdropFilter = '';
      if (flags.clip) target.style.clipPath = '';
    },
  };
}

function pick(o) {
  const out = {};
  for (const k in DEFAULTS) if (o[k] !== undefined) out[k] = o[k];
  return out;
}
    return createGlass;
  })();

  // Unsaved appearance choices are previewed locally until Save or Cancel.
  let previewPrefs = null;
  const readPref = (key, fallback) => previewPrefs && Object.hasOwn(previewPrefs, key)
    ? previewPrefs[key]
    : GM_getValue(key, fallback);

  const glassStyle = document.createElement('style');
  document.head.append(glassStyle);
  const glassElements = new Map();
  const inputGlassSelector = 'input-area-v2, back-to-bottom-fab button.back-to-bottom-fab';
  const menuGlassSelector = '.cdk-overlay-pane gem-menu[role="menu"][data-visible="true"], .cdk-overlay-pane .mat-mdc-menu-panel, .cdk-overlay-pane .at-mentions-v2-panel, .cdk-overlay-pane .luminous-hover-card';
  const glassSelector = `${inputGlassSelector}, ${menuGlassSelector}`;
  let glassObserver = null;
  let glassFrame = 0;
  const glassEffectsEnabled = () => readPref('glassEffects', true);
  const liquidGlassEnabled = () => glassEffectsEnabled() && readPref('liquidGlassInput', true);
  const glassMenusEnabled = () => glassEffectsEnabled() && readPref('liquidGlassMenus', true);
  const restoreGlassElement = (element, item) => {
    item.controller.destroy();
    element.style.filter = item.original.filter;
    element.style.backdropFilter = item.original.backdrop;
    element.style.webkitBackdropFilter = item.original.webkitBackdrop;
    glassElements.delete(element);
  };
  const syncGlassElements = () => {
    glassFrame = 0;
    for (const [element, item] of glassElements) {
      if (!element.isConnected || !element.matches(glassSelector) ||
          !(item.isMenu ? glassMenusEnabled() : liquidGlassEnabled())) {
        restoreGlassElement(element, item);
      }
    }
    for (const element of document.querySelectorAll(glassSelector)) {
      const isMenu = element.matches(menuGlassSelector);
      if (!(isMenu ? glassMenusEnabled() : liquidGlassEnabled())) continue;
      if (glassElements.has(element)) continue;
      const original = {
        filter: element.style.filter,
        backdrop: element.style.backdropFilter,
        webkitBackdrop: element.style.webkitBackdropFilter,
      };
      const isArrow = element.matches('button');
      const controller = createLiquidGlass(element, {
        mode: 'backdrop', fit: true, radius: isArrow ? 10 : isMenu ? (parseFloat(getComputedStyle(element).borderTopLeftRadius) || 20) : 32,
        refraction: isArrow ? 8 : 18,
        bezel: .5, blur: 2, specular: .5, chroma: 0,
        fallback: 'blur(16px) saturate(1.6)',
      });
      glassElements.set(element, { controller, original, isMenu });
    }
  };
  const applyLiquidGlass = () => {
    const inputs = liquidGlassEnabled();
    const menus = glassMenusEnabled();
    glassStyle.textContent = (inputs ? `
      input-area-v2 {
        background: color-mix(in srgb, var(--gem-sys-color--surface, #fff) 76%, transparent) !important;
        backdrop-filter: blur(12px) saturate(1.4);
        -webkit-backdrop-filter: blur(12px) saturate(1.4);
        box-shadow: 0 2px 12px rgba(0,0,0,.16), inset 0 0 0 1px rgba(255,255,255,.55) !important;
      }
      @media (prefers-reduced-transparency: reduce) {
        input-area-v2, back-to-bottom-fab button.back-to-bottom-fab {
          background: var(--gem-sys-color--surface, #fff) !important;
          backdrop-filter: none !important;
          -webkit-backdrop-filter: none !important;
        }
      }
    ` : '') + (menus ? `
      ${menuGlassSelector} {
        background: color-mix(in srgb, var(--gem-sys-color--surface, #fff) 82%, transparent) !important;
        backdrop-filter: blur(16px) saturate(1.6);
        -webkit-backdrop-filter: blur(16px) saturate(1.6);
      }
      .cdk-overlay-pane .luminous-hover-card {
        background: color-mix(in srgb, var(--gem-sys-color--surface, #fff) 94%, transparent) !important;
      }
      .cdk-overlay-pane .at-mentions-v2-panel {
        --top-gradient-color: transparent;
        --bottom-gradient-color: transparent;
      }
      .cdk-overlay-pane.at-mentions-menu-redesign-panel {
        translate: 0 -16px !important;
      }
      .cdk-overlay-pane .at-mentions-v2-panel .top-gradient,
      .cdk-overlay-pane .at-mentions-v2-panel .bottom-gradient {
        display: none !important;
      }
      .cdk-overlay-pane gem-menu[role="menu"][data-visible="true"]:not(:has([aria-expanded="true"])) {
        overflow: clip !important;
      }
      #gemini-refined-higher-limits .hl-badge,
      #gemini-refined-higher-limits .hl-card {
        background: color-mix(in srgb, var(--gem-sys-color--surface, #fff) 84%, transparent) !important;
        backdrop-filter: blur(16px) saturate(1.6);
        -webkit-backdrop-filter: blur(16px) saturate(1.6);
      }
      @media (prefers-reduced-transparency: reduce) {
        ${menuGlassSelector},
        #gemini-refined-higher-limits .hl-badge,
        #gemini-refined-higher-limits .hl-card {
          background: var(--gem-sys-color--surface, #fff) !important;
          backdrop-filter: none !important;
          -webkit-backdrop-filter: none !important;
        }
      }
    ` : '');
    if (!inputs && !menus) {
      glassObserver?.disconnect();
      glassObserver = null;
      if (glassFrame) cancelAnimationFrame(glassFrame);
      glassFrame = 0;
      for (const [element, item] of glassElements) restoreGlassElement(element, item);
      glassElements.clear();
      return;
    }
    if (!glassObserver) {
      glassObserver = new MutationObserver(records => {
        const changed = records.some(record => record.type === 'attributes'
          ? record.target.matches('gem-menu[role="menu"]')
          : [...record.addedNodes, ...record.removedNodes].some(node =>
              node.nodeType === Node.ELEMENT_NODE && (node.matches(glassSelector) || node.querySelector(glassSelector))));
        if (changed && !glassFrame) glassFrame = requestAnimationFrame(syncGlassElements);
      });
      glassObserver.observe(document.body, { childList: true, subtree: true, attributes: true, attributeFilter: ['data-visible'] });
    }
    syncGlassElements();
  };
  applyLiquidGlass();

  const expandStyle = document.createElement('style');
  document.head.append(expandStyle);
  const alwaysExpandMessages = () => readPref('alwaysExpandMessages', false);
  const applyExpandMessages = enabled => {
    expandStyle.textContent = enabled ? `
      user-query .query-text.collapsed { max-height: none !important; overflow: visible !important; }
      user-query .luminous-toggle-container { display: none !important; }
      user-query .user-query-bubble-with-background:has(.luminous-toggle-container) { padding-bottom: 10px !important; }
    ` : '';
  };
  applyExpandMessages(alwaysExpandMessages());

  const feedbackStyle = document.createElement('style');
  document.head.append(feedbackStyle);
  const hideFeedback = () => readPref('hideFeedback', false);
  const applyFeedbackVisibility = hidden => {
    feedbackStyle.textContent = hidden
      ? 'model-response [data-test-id="thumb-up-button"], model-response [data-test-id="thumb-down-button"] { display: none !important; }'
      : '';
  };
  applyFeedbackVisibility(hideFeedback());

  const tooltipStyle = document.createElement('style');
  document.head.append(tooltipStyle);
  const hideTooltips = () => readPref('hideTooltips', false);
  const applyTooltipVisibility = hidden => {
    tooltipStyle.textContent = hidden
      ? '.cdk-overlay-pane.mat-mdc-tooltip-panel, mat-tooltip-component { visibility: hidden !important; }'
      : '';
  };
  applyTooltipVisibility(hideTooltips());

  const getAppStyle = document.createElement('style');
  document.head.append(getAppStyle);
  const hideGetApp = () => readPref('hideGetApp', false);
  const applyGetAppVisibility = hidden => {
    getAppStyle.textContent = hidden
      ? 'top-bar-actions desktop-get-app-button { display: none !important; }'
      : '';
  };
  applyGetAppVisibility(hideGetApp());

  const sidebarFooterStyle = document.createElement('style');
  document.head.append(sidebarFooterStyle);
  const hideActivity = () => readPref('hideActivity', false);
  const hideLocation = () => readPref('hideLocation', false);
  const tagSidebarFooterItems = () => {
    const clean = el => {
      const clone = el.cloneNode(true);
      clone.querySelectorAll('mat-icon, svg, .cdk-visually-hidden, .sr-only').forEach(n => n.remove());
      return (clone.textContent || '').replace(/\s+/g, ' ').trim();
    };
    const sidebars = document.querySelectorAll('[data-minigem-sidebar="1"], bard-sidenav, side-navigation-content, side-navigation-v2, nav, aside');
    const roots = sidebars.length ? sidebars : [document.body];
    for (const root of roots) {
      if (!root) continue;
      for (const el of root.querySelectorAll('a, button, [role="button"], [role="listitem"]')) {
        if (el.hasAttribute('data-gr-sidebar-activity')) continue;
        const r = el.getBoundingClientRect();
        if (r.height < 16 || r.height > 64 || r.top < window.innerHeight * 0.45) continue;
        const label = clean(el);
        const aria = (el.getAttribute('aria-label') || '').trim();
        const href = el.getAttribute('href') || '';
        const icon = (el.querySelector('mat-icon')?.textContent || '').trim().toLowerCase();
        if (/^activity$/i.test(label) || /^activity$/i.test(aria) || href.includes('myactivity.google.com') || (icon === 'history' && r.top > window.innerHeight * 0.6)) {
          const wrapper = el.parentElement && el.parentElement.children.length === 1 && el.parentElement.getBoundingClientRect().height <= 68
            ? el.parentElement
            : el;
          wrapper.setAttribute('data-gr-sidebar-activity', '1');
        }
      }
      for (const el of root.querySelectorAll('location-footer, bard-location-footer, .location-footer, div, section, p, span')) {
        if (el.hasAttribute('data-gr-sidebar-location')) continue;
        const txt = (el.textContent || '');
        const isLocTag = el.matches('location-footer, bard-location-footer, .location-footer');
        if (!isLocTag && !/\b(based on your places|from your ip address|update location)\b/i.test(txt)) continue;
        if (/\bactivity\b/i.test(txt) || /\bnew chat\b/i.test(txt)) continue;
        const r = el.getBoundingClientRect();
        if (!isLocTag && (r.height < 14 || r.height > 96 || r.top < window.innerHeight * 0.5)) continue;
        // Walk up to the full location row (includes the bullet dot & refresh icon, stops before Activity or profile row)
        let row = el;
        let cur = el.parentElement;
        while (cur && cur !== root && cur !== document.body) {
          const cr = cur.getBoundingClientRect();
          const ctxt = cur.textContent || '';
          const hasProfile = Boolean(cur.querySelector('img')) || /\bsettings\b/i.test(ctxt);
          if (cr.height <= 96 && !/\bactivity\b/i.test(ctxt) && !hasProfile) {
            row = cur;
            cur = cur.parentElement;
          } else {
            break;
          }
        }
        row.setAttribute('data-gr-sidebar-location', '1');
        // Mark the outer footer wrapper (holding profile/Activity/Location) so it shrinks to fit when items hide
        if (cur && cur !== root && cur !== document.body && cur.getBoundingClientRect().height <= 260) {
          cur.setAttribute('data-gr-sidebar-footer-box', '1');
        }
      }
    }
  };
  const collapseEmptyFooterWrappers = () => {
    document.querySelectorAll('[data-gr-sidebar-empty="1"]').forEach(el => el.removeAttribute('data-gr-sidebar-empty'));
    for (const hidden of document.querySelectorAll('[data-gr-sidebar-activity="1"], [data-gr-sidebar-location="1"], location-footer, bard-location-footer')) {
      if (getComputedStyle(hidden).display !== 'none') continue;
      let p = hidden.parentElement;
      while (p && p !== document.body && !p.hasAttribute('data-minigem-sidebar')) {
        const visibleKids = [...p.children].filter(k => getComputedStyle(k).display !== 'none' && getComputedStyle(k).visibility !== 'hidden');
        if (visibleKids.length === 0) {
          p.setAttribute('data-gr-sidebar-empty', '1');
          p = p.parentElement;
        } else {
          // Ensure the footer container holding the remaining profile row shrinks smoothly
          if (p.getBoundingClientRect().height <= 260) {
            p.setAttribute('data-gr-sidebar-footer-box', '1');
          }
          break;
        }
      }
    }
  };
  const applySidebarFooterVisibility = () => {
    const act = hideActivity();
    const loc = hideLocation();
    if (act || loc) tagSidebarFooterItems();
    sidebarFooterStyle.textContent = (act ? `
      [data-gr-sidebar-activity="1"],
      [data-test-id="activity-button"],
      a[href*="myactivity.google.com"] { display: none !important; }
    ` : '') + (loc ? `
      [data-gr-sidebar-location="1"],
      location-footer,
      bard-location-footer,
      .location-footer { display: none !important; }
    ` : '') + ((act || loc) ? `
      [data-gr-sidebar-empty="1"] { display: none !important; }
      [data-gr-sidebar-footer-box="1"] {
        height: auto !important;
        min-height: 0 !important;
        padding-top: 4px !important;
      }
    ` : '');
    if (act || loc) requestAnimationFrame(collapseEmptyFooterWrappers);
    else document.querySelectorAll('[data-gr-sidebar-empty="1"]').forEach(el => el.removeAttribute('data-gr-sidebar-empty'));
  };
  applySidebarFooterVisibility();
  const sidebarFooterObserver = new MutationObserver(() => {
    if (hideActivity() || hideLocation()) {
      tagSidebarFooterItems();
      collapseEmptyFooterWrappers();
    }
  });
  if (document.body) sidebarFooterObserver.observe(document.body, { childList: true, subtree: true });
  setTimeout(applySidebarFooterVisibility, 500);
  setTimeout(applySidebarFooterVisibility, 1800);

  const ptTimeFormatter = new Intl.DateTimeFormat('en-US', {
    timeZone: 'America/Los_Angeles',
    hour: 'numeric',
    minute: 'numeric',
    hourCycle: 'h23',
  });
  const localTimeFormatter = new Intl.DateTimeFormat(undefined, {
    hour: 'numeric',
    minute: '2-digit',
  });
  const ptClockMinutes = (now = new Date()) => {
    const parts = ptTimeFormatter.formatToParts(now);
    const hour = Number(parts.find(p => p.type === 'hour')?.value);
    const minute = Number(parts.find(p => p.type === 'minute')?.value);
    return Number.isFinite(hour) && Number.isFinite(minute) ? hour * 60 + minute : -1;
  };
  const isHigherLimitsWindow = (now = new Date()) => {
    const mins = ptClockMinutes(now);
    return mins >= 12 * 60 && mins < 22 * 60;
  };
  const higherLimitsExplainerText = (now = new Date()) => {
    const base = 'Ask, create, and do more with higher Gemini usage limits from 12:00 pm to 10:00 pm PT';
    const localTz = Intl.DateTimeFormat().resolvedOptions().timeZone;
    const mins = ptClockMinutes(now);
    if (mins < 0 || localTz === 'America/Los_Angeles') return `${base}.`;
    const start = new Date(now.getTime() + (12 * 60 - mins) * 60000);
    const end = new Date(now.getTime() + (22 * 60 - mins) * 60000);
    return `${base} (${localTimeFormatter.format(start)}–${localTimeFormatter.format(end)} local).`;
  };
  const showHigherLimits = () => readPref('showHigherLimits', true);
  let higherLimitsEl = null;
  let higherLimitsBodyEl = null;
  const applyHigherLimitsIndicator = (enabled = showHigherLimits()) => {
    const now = new Date();
    const active = Boolean(enabled) && isHigherLimitsWindow(now);
    if (!active) {
      higherLimitsEl?.remove();
      higherLimitsEl = null;
      higherLimitsBodyEl = null;
      return;
    }
    if (!higherLimitsEl || !higherLimitsEl.isConnected) {
      higherLimitsEl = document.createElement('div');
      higherLimitsEl.id = 'gemini-refined-higher-limits';
      const badge = document.createElement('button');
      badge.type = 'button';
      badge.className = 'hl-badge';
      badge.textContent = '🔥';
      badge.setAttribute('aria-label', 'Higher Gemini usage limits active');
      badge.setAttribute('aria-describedby', 'gemini-refined-higher-limits-card');
      const card = document.createElement('div');
      card.id = 'gemini-refined-higher-limits-card';
      card.className = 'hl-card';
      card.setAttribute('role', 'tooltip');
      const title = document.createElement('p');
      title.className = 'hl-title';
      title.textContent = 'Higher limits active';
      higherLimitsBodyEl = document.createElement('p');
      higherLimitsBodyEl.className = 'hl-body';
      card.append(title, higherLimitsBodyEl);
      higherLimitsEl.append(card, badge);
      document.body.append(higherLimitsEl);
    }
    higherLimitsBodyEl.textContent = higherLimitsExplainerText(now);
  };
  applyHigherLimitsIndicator();
  setInterval(() => applyHigherLimitsIndicator(), 30000);

  const responseWidthStyle = document.createElement('style');
  document.head.append(responseWidthStyle);
  const widerResponses = () => readPref('widerResponses', true);
  const responseWidth = () => {
    const value = Number(readPref('responseWidth', 80));
    return Number.isInteger(value) && value >= 40 && value <= 100 ? value : 80;
  };
  const applyResponseWidth = (enabled, value) => {
    responseWidthStyle.textContent = enabled ? `
      .conversation-container .markdown-main-panel > * {
        max-width: ${value}% !important;
        margin-left: auto !important;
        margin-right: auto !important;
      }
      .conversation-container user-query,
      pending-request.conversation-container > thinking-dots-animation,
      .conversation-container .response-container-header,
      .conversation-container thinking-overlay,
      .conversation-container .model-response-label-announcer,
      .conversation-container .response-footer,
      .conversation-container .response-container-footer,
      .conversation-container model-response-disclaimers {
        max-width: ${value}% !important;
      }
      .conversation-container .markdown-main-panel .table-content {
        width: 100% !important;
        padding-left: 0 !important;
        padding-right: 0 !important;
        box-sizing: border-box !important;
      }
      .conversation-container .markdown-main-panel .table-content table {
        max-width: none !important;
      }
      .conversation-container .markdown-main-panel .table-footer {
        padding-left: 0 !important;
        padding-right: 0 !important;
        min-height: 32px;
      }
      .conversation-container .markdown-main-panel .table-footer .overflow-menu-button,
      .conversation-container .markdown-main-panel .table-footer .overflow-menu-button > button {
        width: 32px !important;
        height: 32px !important;
        flex: none;
      }
    ` : '';
  };
  applyResponseWidth(widerResponses(), responseWidth());

  const tableStyleElement = document.createElement('style');
  document.head.append(tableStyleElement);
  const tableStyle = () => readPref('tableStyle', 'beaver');
  const applyTableStyle = style => {
    tableStyleElement.textContent = style === 'beaver' ? `
      .conversation-container .markdown-main-panel .horizontal-scroll-wrapper:has(table) {
        max-width: ${widerResponses() ? `${responseWidth()}%` : '708px'} !important;
        margin-left: auto !important; margin-right: auto !important;
      }
      .conversation-container .markdown-main-panel .table-content:has(table) {
        box-sizing: border-box !important; width: 100% !important; margin: 0 auto !important;
        padding: 0 !important; overflow-x: auto !important;
        border: 0 !important; box-shadow: none !important;
        border-radius: 16px !important;
        background: color-mix(in srgb, var(--gem-sys-color--on-surface, #1f1f1f) 1%, transparent) !important;
      }
      body message-content .markdown-main-panel .table-content table {
        display: table !important; width: 100% !important; max-width: none !important; margin: 0 !important; padding: 0 !important;
        border: 0 !important; border-collapse: collapse !important; border-spacing: 0 !important;
        font-size: calc(var(--gm-chat-font-size, 16px) * .94) !important; line-height: 1.5 !important;
      }
      body message-content .markdown-main-panel .table-content table th {
        padding: 8px 14px !important; border: 0 !important;
        background: color-mix(in srgb, var(--gem-sys-color--on-surface, #1f1f1f) 2.5%, transparent) !important;
        color: var(--gem-sys-color--on-surface-variant, #444746) !important;
        font-size: calc(var(--gm-chat-font-size, 16px) * .82) !important;
        font-weight: 500 !important; letter-spacing: .02em !important; text-align: left !important; white-space: nowrap !important;
      }
      /* Gemini adds inset per-cell separators; Improved style has none. */
      body message-content .markdown-main-panel .table-content table :is(th, td)::after {
        content: none !important;
      }
      body message-content .markdown-main-panel .table-content table tbody tr { background: transparent !important; }
      body message-content .markdown-main-panel .table-content table tbody tr:nth-child(even) {
        background: color-mix(in srgb, var(--gem-sys-color--on-surface, #1f1f1f) 1.8%, transparent) !important;
      }
      body message-content .markdown-main-panel .table-content table td {
        padding: 9px 14px !important; border: 0 !important;
        vertical-align: top !important; background: transparent !important;
        color: var(--gem-sys-color--on-surface, #1f1f1f) !important;
        font-size: calc(var(--gm-chat-font-size, 16px) * .94) !important; line-height: 1.5 !important;
      }
    ` : '';
  };
  applyTableStyle(tableStyle());

  const fadeStyle = document.createElement('style');
  document.head.append(fadeStyle);
  const hideComposerFade = () => readPref('hideComposerFade', false);
  const applyComposerFade = hide => {
    fadeStyle.textContent = hide
      ? 'input-container.input-gradient, input-container.input-gradient::before { background-image: none !important; }'
      : '';
  };
  applyComposerFade(hideComposerFade());

  // Color palettes copied from Beaver’s codeThemes.ts.
  const CODE_THEMES = {
    "catppuccin-mocha": {"id":"catppuccin-mocha","label":"Catppuccin Mocha","type":"dark","bg":"#1e1e2e","headerBg":"#181825","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#cdd6f4","headerText":"#bac2de","comment":"#6c7086","keyword":"#cba6f7","string":"#a6e3a1","function":"#89b4fa","number":"#fab387","variable":"#f9e2af","operator":"#89dceb","tag":"#f38ba8","punctuation":"#9399b2"},
    "catppuccin-macchiato": {"id":"catppuccin-macchiato","label":"Catppuccin Macchiato","type":"dark","bg":"#24273a","headerBg":"#1e2030","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#cad3f5","headerText":"#b8c0e0","comment":"#6e738d","keyword":"#c6a0f6","string":"#a6da95","function":"#8aadf4","number":"#f5a97f","variable":"#eed49f","operator":"#8bd5ca","tag":"#ed8796","punctuation":"#939ab7"},
    "catppuccin-frappe": {"id":"catppuccin-frappe","label":"Catppuccin Frappé","type":"dark","bg":"#303446","headerBg":"#292c3c","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#c6d0f5","headerText":"#b5bfe2","comment":"#737994","keyword":"#ca9ee6","string":"#a6d189","function":"#8caaee","number":"#ef9f76","variable":"#e5c890","operator":"#81c8be","tag":"#e78284","punctuation":"#949cbb"},
    "catppuccin-latte": {"id":"catppuccin-latte","label":"Catppuccin Latte","type":"light","bg":"#eff1f5","headerBg":"#e6e9ef","border":"rgba(0, 0, 0, 0.12)","headerBorder":"rgba(0, 0, 0, 0.08)","text":"#4c4f69","headerText":"#5c5f77","comment":"#9ca0b0","keyword":"#8839ef","string":"#40a02b","function":"#1e66f5","number":"#fe640b","variable":"#df8e1d","operator":"#04a5e5","tag":"#d20f39","punctuation":"#7c7f93"},
    "one-dark": {"id":"one-dark","label":"One Dark","type":"dark","bg":"#282c34","headerBg":"#21252b","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#abb2bf","headerText":"#9da5b4","comment":"#5c6370","keyword":"#c678dd","string":"#98c379","function":"#61afef","number":"#d19a66","variable":"#e5c07b","operator":"#56b6c2","tag":"#e06c75","punctuation":"#abb2bf"},
    "one-light": {"id":"one-light","label":"One Light","type":"light","bg":"#fafafa","headerBg":"#f0f0f0","border":"rgba(0, 0, 0, 0.12)","headerBorder":"rgba(0, 0, 0, 0.08)","text":"#383a42","headerText":"#4f525d","comment":"#a0a1a7","keyword":"#a626a4","string":"#50a14f","function":"#4078f2","number":"#986801","variable":"#c18401","operator":"#0184bc","tag":"#e45649","punctuation":"#383a42"},
    "github-dark": {"id":"github-dark","label":"GitHub Dark","type":"dark","bg":"#0d1117","headerBg":"#161b22","border":"rgba(255, 255, 255, 0.12)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#c9d1d9","headerText":"#8b949e","comment":"#8b949e","keyword":"#ff7b72","string":"#a5d6ff","function":"#d2a8ff","number":"#79c0ff","variable":"#ffa657","operator":"#ff7b72","tag":"#7ee787","punctuation":"#c9d1d9"},
    "github-light": {"id":"github-light","label":"GitHub Light","type":"light","bg":"#ffffff","headerBg":"#f6f8fa","border":"rgba(0, 0, 0, 0.12)","headerBorder":"rgba(0, 0, 0, 0.08)","text":"#24292f","headerText":"#57606a","comment":"#6e7781","keyword":"#cf222e","string":"#0a3069","function":"#8250df","number":"#0550ae","variable":"#953800","operator":"#cf222e","tag":"#116329","punctuation":"#24292f"},
    "dracula": {"id":"dracula","label":"Dracula","type":"dark","bg":"#282a36","headerBg":"#21222c","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#f8f8f2","headerText":"#bd93f9","comment":"#6272a4","keyword":"#ff79c6","string":"#f1fa8c","function":"#50fa7b","number":"#bd93f9","variable":"#8be9fd","operator":"#ff79c6","tag":"#ff5555","punctuation":"#f8f8f2"},
    "nord": {"id":"nord","label":"Nord","type":"dark","bg":"#2e3440","headerBg":"#242933","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#d8dee9","headerText":"#88c0d0","comment":"#4c566a","keyword":"#81a1c1","string":"#a3be8c","function":"#88c0d0","number":"#b48ead","variable":"#ebcb8b","operator":"#81a1c1","tag":"#bf616a","punctuation":"#eceff4"},
    "tokyo-night": {"id":"tokyo-night","label":"Tokyo Night","type":"dark","bg":"#1a1b26","headerBg":"#16161e","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#a9b1d6","headerText":"#7aa2f7","comment":"#565f89","keyword":"#bb9af7","string":"#9ece6a","function":"#7aa2f7","number":"#ff9e64","variable":"#e0af68","operator":"#89ddff","tag":"#f7768e","punctuation":"#c0caf5"},
    "solarized-dark": {"id":"solarized-dark","label":"Solarized Dark","type":"dark","bg":"#002b36","headerBg":"#073642","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#839496","headerText":"#93a1a1","comment":"#586e75","keyword":"#859900","string":"#2aa198","function":"#268bd2","number":"#d33682","variable":"#b58900","operator":"#859900","tag":"#cb4b16","punctuation":"#93a1a1"},
    "solarized-light": {"id":"solarized-light","label":"Solarized Light","type":"light","bg":"#fdf6e3","headerBg":"#eee8d5","border":"rgba(0, 0, 0, 0.12)","headerBorder":"rgba(0, 0, 0, 0.08)","text":"#657b83","headerText":"#586e75","comment":"#93a1a1","keyword":"#859900","string":"#2aa198","function":"#268bd2","number":"#d33682","variable":"#b58900","operator":"#859900","tag":"#cb4b16","punctuation":"#657b83"},
    "monokai": {"id":"monokai","label":"Monokai","type":"dark","bg":"#272822","headerBg":"#1e1f1c","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#f8f8f2","headerText":"#a6e22e","comment":"#75715e","keyword":"#f92672","string":"#e6db74","function":"#a6e22e","number":"#ae81ff","variable":"#fd971f","operator":"#f92672","tag":"#f92672","punctuation":"#f8f8f2"},
    "material-theme-darker": {"id":"material-theme-darker","label":"Material Darker","type":"dark","bg":"#212121","headerBg":"#181818","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#eeffff","headerText":"#82aaff","comment":"#545454","keyword":"#c792ea","string":"#c3e88d","function":"#82aaff","number":"#f78c6c","variable":"#ffcb6b","operator":"#89ddff","tag":"#f07178","punctuation":"#89ddff"},
    "material-theme-ocean": {"id":"material-theme-ocean","label":"Material Ocean","type":"dark","bg":"#0f111a","headerBg":"#090b10","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#8f93a2","headerText":"#82aaff","comment":"#464b5d","keyword":"#c792ea","string":"#c3e88d","function":"#82aaff","number":"#f78c6c","variable":"#ffcb6b","operator":"#89ddff","tag":"#f07178","punctuation":"#89ddff"},
    "material-theme-palenight": {"id":"material-theme-palenight","label":"Material Palenight","type":"dark","bg":"#292d3e","headerBg":"#202330","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#a6accd","headerText":"#82aaff","comment":"#676e95","keyword":"#c792ea","string":"#c3e88d","function":"#82aaff","number":"#f78c6c","variable":"#ffcb6b","operator":"#89ddff","tag":"#f07178","punctuation":"#89ddff"},
    "night-owl": {"id":"night-owl","label":"Night Owl","type":"dark","bg":"#011627","headerBg":"#010f1a","border":"rgba(255, 255, 255, 0.12)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#d6deeb","headerText":"#82aaff","comment":"#637777","keyword":"#c792ea","string":"#ecc48d","function":"#82aaff","number":"#f78c6c","variable":"#addb67","operator":"#7fdbca","tag":"#ff5874","punctuation":"#c792ea"},
    "synthwave-84": {"id":"synthwave-84","label":"Synthwave '84","type":"dark","bg":"#262335","headerBg":"#1e1b2b","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#f92aad","headerText":"#36f9f6","comment":"#614d85","keyword":"#fed857","string":"#ff7edb","function":"#36f9f6","number":"#f97e72","variable":"#fe4450","operator":"#fede5d","tag":"#72f1b8","punctuation":"#fede5d"},
    "gruvbox-dark": {"id":"gruvbox-dark","label":"Gruvbox Dark","type":"dark","bg":"#282828","headerBg":"#1d2021","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#ebdbb2","headerText":"#fabd2f","comment":"#928374","keyword":"#fb4934","string":"#b8bb26","function":"#b8bb26","number":"#d3869b","variable":"#fabd2f","operator":"#8ec07c","tag":"#fe8019","punctuation":"#ebdbb2"},
    "gruvbox-light": {"id":"gruvbox-light","label":"Gruvbox Light","type":"light","bg":"#fbf1c7","headerBg":"#f2e5bc","border":"rgba(0, 0, 0, 0.12)","headerBorder":"rgba(0, 0, 0, 0.08)","text":"#3c3836","headerText":"#7c6f64","comment":"#928374","keyword":"#9d0006","string":"#79740e","function":"#b57614","number":"#8f3f71","variable":"#b57614","operator":"#427b58","tag":"#af3a03","punctuation":"#3c3836"},
    "shades-of-purple": {"id":"shades-of-purple","label":"Shades of Purple","type":"dark","bg":"#2d2b55","headerBg":"#222040","border":"rgba(255, 255, 255, 0.12)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#ffffff","headerText":"#fad000","comment":"#b362ff","keyword":"#ff9d00","string":"#a5ff90","function":"#fad000","number":"#ff628c","variable":"#9effff","operator":"#ff9d00","tag":"#ff628c","punctuation":"#ffffff"},
    "laserwave": {"id":"laserwave","label":"LaserWave","type":"dark","bg":"#27212e","headerBg":"#1d1823","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#ffffff","headerText":"#74dfc4","comment":"#91889b","keyword":"#74dfc4","string":"#ffe261","function":"#40b4c4","number":"#b381c5","variable":"#eb64b9","operator":"#74dfc4","tag":"#eb64b9","punctuation":"#ffffff"},
    "vitesse-dark": {"id":"vitesse-dark","label":"Vitesse Dark","type":"dark","bg":"#121212","headerBg":"#090909","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#dbd7ca","headerText":"#80a665","comment":"#758575","keyword":"#4d9375","string":"#c98a7d","function":"#80a665","number":"#4d9375","variable":"#bd976a","operator":"#66cccc","tag":"#cb7676","punctuation":"#dbd7ca"},
    "vitesse-light": {"id":"vitesse-light","label":"Vitesse Light","type":"light","bg":"#ffffff","headerBg":"#f4f4f4","border":"rgba(0, 0, 0, 0.12)","headerBorder":"rgba(0, 0, 0, 0.08)","text":"#393a34","headerText":"#59873a","comment":"#a0ada0","keyword":"#2f6348","string":"#a65e2b","function":"#59873a","number":"#2f6348","variable":"#8b6c37","operator":"#3a8b8b","tag":"#994040","punctuation":"#393a34"},
    "min-dark": {"id":"min-dark","label":"Min Dark","type":"dark","bg":"#1f1f1f","headerBg":"#161616","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#b3b3b3","headerText":"#e5c07b","comment":"#606060","keyword":"#ffffff","string":"#98c379","function":"#e5c07b","number":"#d19a66","variable":"#ffffff","operator":"#b3b3b3","tag":"#e06c75","punctuation":"#b3b3b3"},
    "min-light": {"id":"min-light","label":"Min Light","type":"light","bg":"#ffffff","headerBg":"#f5f5f5","border":"rgba(0, 0, 0, 0.12)","headerBorder":"rgba(0, 0, 0, 0.08)","text":"#333333","headerText":"#666666","comment":"#999999","keyword":"#111111","string":"#50a14f","function":"#c18401","number":"#986801","variable":"#111111","operator":"#333333","tag":"#e45649","punctuation":"#333333"},
  };

  const codeStyle = document.createElement('style');
  document.head.append(codeStyle);
  const codeTheme = () => readPref('codeTheme', 'auto');
  const applyCodeTheme = id => {
    if (!id) {
      codeStyle.textContent = '';
      return;
    }
    const background = getComputedStyle(document.body).backgroundColor.match(/\d+/g);
    const dark = background && (Number(background[0]) * 299 + Number(background[1]) * 587 + Number(background[2]) * 114) / 1000 < 128;
    const theme = CODE_THEMES[id === 'auto' ? (dark ? 'catppuccin-mocha' : 'one-light') : id] || CODE_THEMES['catppuccin-mocha'];
    codeStyle.textContent = `
      message-content code-block .formatted-code-block-internal-container {
        --cb-bg: color-mix(in srgb, ${theme.bg} 50%, ${theme.headerBg}); --cb-header-bg: ${theme.headerBg};
        --cb-border: ${theme.border}; --cb-header-border: ${theme.headerBorder};
        --cb-text: ${theme.text}; --cb-header-text: ${theme.headerText};
        --cb-comment: ${theme.comment}; --cb-keyword: ${theme.keyword};
        --cb-string: ${theme.string}; --cb-function: ${theme.function};
        --cb-number: ${theme.number}; --cb-variable: ${theme.variable};
        --cb-operator: ${theme.operator}; --cb-tag: ${theme.tag};
        --cb-punctuation: ${theme.punctuation};
        padding: 0 !important; border: 0 !important;
        border-radius: 16px !important; background: var(--cb-bg) !important;
        overflow: hidden !important; box-shadow: none !important;
      }
      message-content code-block .code-block-decoration {
        box-sizing: border-box !important; height: 30px !important; min-height: 30px !important;
        padding: 0 8px 0 14px !important; border-bottom: 0 !important;
        background: var(--cb-header-bg) !important; color: var(--cb-header-text) !important;
        font: 500 10px/1 ui-monospace, "SF Mono", Menlo, Consolas, monospace !important;
        text-transform: uppercase; letter-spacing: .03em;
      }
      message-content code-block .code-block-decoration .buttons { display: flex !important; align-items: center !important; height: 100% !important; }
      message-content code-block .code-block-decoration button {
        width: 28px !important; height: 28px !important; color: var(--cb-header-text) !important;
      }
      message-content code-block .code-block-decoration mat-icon { color: var(--cb-header-text) !important; font-size: 16px !important; width: 16px !important; height: 16px !important; }
      message-content code-block pre { margin: 0 !important; padding: 0 !important; background: var(--cb-bg) !important; }
      message-content code-block pre code {
        box-sizing: border-box !important; padding: 10px 14px !important; background: var(--cb-bg) !important;
        color: var(--cb-text) !important; font: 12px/1.55 ui-monospace, "SF Mono", "JetBrains Mono", Menlo, Consolas, monospace !important;
        white-space: pre !important; overflow-x: auto !important; tab-size: 4 !important;
      }
      message-content code-block .hljs-comment, message-content code-block .hljs-quote { color: var(--cb-comment) !important; font-style: italic; }
      message-content code-block .hljs-keyword, message-content code-block .hljs-selector-tag, message-content code-block .hljs-doctag { color: var(--cb-keyword) !important; }
      message-content code-block .hljs-string, message-content code-block .hljs-regexp, message-content code-block .hljs-attr { color: var(--cb-string) !important; }
      message-content code-block .hljs-title, message-content code-block .hljs-title.function_, message-content code-block .hljs-built_in { color: var(--cb-function) !important; }
      message-content code-block .hljs-number, message-content code-block .hljs-literal { color: var(--cb-number) !important; }
      message-content code-block .hljs-variable, message-content code-block .hljs-params, message-content code-block .hljs-template-variable { color: var(--cb-variable) !important; }
      message-content code-block .hljs-operator { color: var(--cb-operator) !important; }
      message-content code-block .hljs-tag, message-content code-block .hljs-name, message-content code-block .hljs-attribute { color: var(--cb-tag) !important; }
      message-content code-block .hljs-punctuation { color: var(--cb-punctuation) !important; }
    `;
  };
  applyCodeTheme(codeTheme());
  const updateAutoCodeTheme = () => {
    if (codeTheme() === 'auto') applyCodeTheme('auto');
  };
  const themeObserver = new MutationObserver(updateAutoCodeTheme);
  const themeAttributes = { attributes: true, attributeFilter: ['class', 'style', 'data-theme'] };
  themeObserver.observe(document.documentElement, themeAttributes);
  themeObserver.observe(document.body, themeAttributes);
  matchMedia('(prefers-color-scheme: dark)').addEventListener('change', updateAutoCodeTheme);

  const monoFallback = 'ui-monospace, "SF Mono", "JetBrains Mono", Menlo, Consolas, "Liberation Mono", monospace';
  const codeFonts = {
    default: monoFallback,
    'jetbrains-mono': `"JetBrains Mono", ${monoFallback}`,
    'sf-mono': `"SF Mono", Menlo, Monaco, Consolas, ${monoFallback}`,
    'fira-code': `"Fira Code", ${monoFallback}`,
    'cascadia-code': `"Cascadia Code", "Cascadia Mono", ${monoFallback}`,
    menlo: `Menlo, Monaco, "Courier New", ${monoFallback}`,
    consolas: `Consolas, "Liberation Mono", "Courier New", ${monoFallback}`,
    'source-code-pro': `"Source Code Pro", ${monoFallback}`,
    hack: `Hack, "DejaVu Sans Mono", ${monoFallback}`,
    inconsolata: `Inconsolata, ${monoFallback}`,
    monaco: `Monaco, Menlo, ${monoFallback}`,
    'courier-new': `"Courier New", Courier, ${monoFallback}`,
  };
  const codeFontLabels = {
    default: 'Default (SF Mono / JetBrains Mono / Menlo)', 'jetbrains-mono': 'JetBrains Mono',
    'sf-mono': 'SF Mono', 'fira-code': 'Fira Code', 'cascadia-code': 'Cascadia Code',
    menlo: 'Menlo', consolas: 'Consolas', 'source-code-pro': 'Source Code Pro',
    hack: 'Hack', inconsolata: 'Inconsolata', monaco: 'Monaco', 'courier-new': 'Courier New',
  };
  const chatFonts = {
    system: 'system-ui, sans-serif',
    google: '"Google Sans Flex", "Google Sans Text", "Google Sans", sans-serif',
    inter: 'Inter, sans-serif',
    arial: 'Arial, sans-serif',
    helvetica: '"Helvetica Neue", Helvetica, sans-serif',
    georgia: 'Georgia, serif',
  };
  const chatFontLabels = { system: 'System (Beaver default)', google: 'Google Sans', inter: 'Inter', arial: 'Arial', helvetica: 'Helvetica Neue', georgia: 'Georgia' };
  const fontStyle = document.createElement('style');
  document.head.append(fontStyle);
  const fontSize = (key, fallback) => {
    const n = Number(readPref(key, fallback));
    return Number.isInteger(n) && n >= 10 && n <= 30 ? n : fallback;
  };
  const fontFamily = (id, custom, choices, fallback) => {
    if (id === 'custom' && custom.trim() && CSS.supports('font-family', custom)) return `${custom}, ${fallback}`;
    return choices[id] || fallback;
  };
  const applyFonts = () => {
    const chatChoice = readPref('chatFont', '');
    const chatFamily = fontFamily(chatChoice, readPref('chatCustomFont', ''), chatFonts, 'system-ui, sans-serif');
    const codeChoice = readPref('codeFont', 'default');
    const codeFamily = codeChoice === ''
      ? '"Google Sans Code", monospace'
      : fontFamily(codeChoice, readPref('codeCustomFont', ''), codeFonts, monoFallback);
    const chatSize = fontSize('chatFontSize', 16);
    const codeSize = fontSize('codeFontSize', 12);
    fontStyle.textContent = `
      body message-content .markdown-main-panel { --gm-chat-font-size: ${chatSize}px; }
      body message-content .markdown-main-panel, body user-query .query-text, body input-area-v2 .ql-editor,
      body message-content .markdown-main-panel :is(p, li, h1, h2, h3, h4, h5, h6, td, th, blockquote):not(code-block *) {
        ${chatChoice ? `font-family: ${chatFamily} !important;` : ''}
      }
      body message-content .markdown-main-panel :is(p, li, td, th):not(code-block *),
      body user-query .query-text, body input-area-v2 .ql-editor { font-size: ${chatSize}px !important; line-height: 1.5 !important; }
      body message-content .markdown-main-panel h1 { font-size: ${chatSize * 1.6}px !important; }
      body message-content .markdown-main-panel h2 { font-size: ${chatSize * 1.4}px !important; }
      body message-content .markdown-main-panel h3 { font-size: ${chatSize * 1.2}px !important; }
      body message-content .markdown-main-panel h4 { font-size: ${chatSize * 1.1}px !important; }
      body message-content .markdown-main-panel :is(h5, h6) { font-size: ${chatSize}px !important; }
      body message-content .markdown-main-panel code:not(code-block code),
      body user-query .query-text code {
        font-family: ${codeFamily} !important; font-size: .82em !important; line-height: 1.2 !important;
        vertical-align: baseline !important; padding: .06em .28em !important; border: 0 !important; border-radius: 6px !important;
        background: rgba(127, 127, 127, .10) !important; color: inherit !important;
      }
      body message-content code-block pre code {
        font-family: ${codeFamily} !important;
        font-size: ${codeSize}px !important;
      }
    `;
  };
  applyFonts();

  const model = () => GM_getValue('model', '').trim();
  const thinking = () => GM_getValue('thinking', '').trim();

  const sleep = ms => new Promise(resolve => setTimeout(resolve, ms));
  const newChat = (path = location.pathname) => /^\/(?:u\/\d+\/)?(?:app\/?)?$/.test(path);
  const routeKey = (path = location.pathname) => (newChat(path) ? '__new_chat__' : path);
  const visible = el => el && el.getClientRects().length > 0;
  const picker = () => [...document.querySelectorAll('button[aria-label]')]
    .find(el => visible(el) && /^Open mode picker\b/i.test(el.getAttribute('aria-label')));
  const setPickerOpen = (button, open) => {
    if (button && (button.getAttribute('aria-expanded') === 'true') !== open) {
      const key = open ? 'ArrowDown' : 'Escape';
      const keyCode = open ? 40 : 27;
      button.dispatchEvent(new KeyboardEvent('keydown', {
        key, code: key, keyCode, which: keyCode, bubbles: true,
      }));
    }
  };
  const label = el => (el.querySelector('.label')?.textContent || el.textContent || '').trim().replace(/\s+/g, ' ');
  const options = () => [...document.querySelectorAll('[role="menuitemradio"]')].filter(visible);
  const showModelOptions = () => {
    // Gemini's fifth menu opening switches to a periodic picker without thinking controls.
    const listView = document.querySelector('bard-mode-switcher .periodic-compact-container .list-view-btn');
    if (visible(listView)) listView.click();
    return options().filter(el => el.hasAttribute('data-mode-id'));
  };
  const matching = (items, name) => items.find(el => label(el).toLowerCase() === name.toLowerCase());
  const matchesModel = (el, name) => {
    const wanted = name.toLowerCase();
    return label(el).toLowerCase() === wanted ||
      (el.innerText || '').split('\n').some(line => {
        const text = line.trim().toLowerCase();
        return text === wanted || text.replace(/^\d+(?:\.\d+)?\s+/, '') === wanted;
      });
  };

  const readCurrentPrefs = () => ({
    model: model(),
    thinking: thinking(),
    overlayCustomDefaults: Boolean(GM_getValue('overlayCustomDefaults', false)),
    overlayModel: String(GM_getValue('overlayModel', '') || '').trim(),
    overlayThinking: String(GM_getValue('overlayThinking', '') || '').trim(),
    codeTheme: codeTheme(),
    tableStyle: tableStyle(),
    chatFont: GM_getValue('chatFont', ''),
    chatFontSize: fontSize('chatFontSize', 16),
    chatCustomFont: GM_getValue('chatCustomFont', ''),
    codeFont: GM_getValue('codeFont', 'default'),
    codeFontSize: fontSize('codeFontSize', 12),
    codeCustomFont: GM_getValue('codeCustomFont', ''),
    widerResponses: widerResponses(),
    responseWidth: responseWidth(),
    hideComposerFade: hideComposerFade(),
    glassEffects: glassEffectsEnabled(),
    liquidGlassInput: readPref('liquidGlassInput', true),
    liquidGlassMenus: readPref('liquidGlassMenus', true),
    alwaysExpandMessages: alwaysExpandMessages(),
    hideFeedback: hideFeedback(),
    hideTooltips: hideTooltips(),
    hideGetApp: hideGetApp(),
    hideActivity: hideActivity(),
    hideLocation: hideLocation(),
    showHigherLimits: showHigherLimits(),
  });

  const readPickerChoices = async () => {
    await defaultsApplied;
    const deadline = Date.now() + 6000;
    const waitHere = async find => {
      while (Date.now() < deadline) {
        const value = find();
        if (value) return value;
        await sleep(80);
      }
      return null;
    };
    const button = await waitHere(picker);
    if (!button) return { models: [], thinkingLevels: [], pickerError: 'Model picker not found yet. Open a Gemini chat and click refresh.' };

    const conceal = document.createElement('style');
    conceal.textContent = 'bard-mode-switcher .cdk-overlay-popover, .cdk-overlay-pane:has([data-mode-id]) { opacity: 0 !important; pointer-events: none !important; }';
    document.head.append(conceal);
    const opened = button.getAttribute('aria-expanded') !== 'true';
    try {
      if (opened) setPickerOpen(button, true);
      const models = await waitHere(() => {
        const items = showModelOptions();
        return items.length ? items.map(el => ({
          name: label(el),
          description: (el.innerText || '').split('\n').map(s => s.trim()).filter(Boolean).join(' — '),
          disabled: el.getAttribute('aria-disabled') === 'true' || el.dataset.modeId?.startsWith('upsell_'),
        })) : null;
      });
      if (!models) {
        return { models: [], thinkingLevels: [], pickerError: 'Could not read models from Gemini picker.' };
      }
      let thinkingLevels = [];
      const submenu = [...document.querySelectorAll('[role="menuitem"]')]
        .find(el => visible(el) && el.getAttribute('value') === 'thinking_level');
      if (submenu) {
        let lastClick = 0;
        thinkingLevels = await waitHere(() => {
          if (submenu.getAttribute('aria-expanded') !== 'true' && Date.now() - lastClick >= 260) {
            lastClick = Date.now();
            submenu.click();
          }
          const items = options().filter(el => !el.hasAttribute('data-mode-id'));
          return items.length ? items.map(el => ({
            name: label(el),
            disabled: el.getAttribute('aria-disabled') === 'true',
          })) : null;
        }) || [];
      }
      return { models, thinkingLevels, pickerError: '' };
    } finally {
      if (opened) setPickerOpen(button, false);
      const closeDeadline = Date.now() + 800;
      while (options().length && Date.now() < closeDeadline) {
        await sleep(25);
      }
      conceal.remove();
    }
  };

  globalThis.__miniGemSettingsBridge = {
    async getState(includePickerOptions) {
      const prefs = readCurrentPrefs();
      if (!includePickerOptions) return { prefs };
      const extra = await readPickerChoices();
      return { prefs, ...extra };
    },
    updatePrefs(patch) {
      if (!patch || typeof patch !== 'object') return;
      for (const [k, v] of Object.entries(patch)) {
        GM_setValue(k, v);
      }
      if ('widerResponses' in patch || 'responseWidth' in patch) {
        applyResponseWidth(widerResponses(), responseWidth());
        applyTableStyle(tableStyle());
      }
      if ('tableStyle' in patch) applyTableStyle(tableStyle());
      if ('hideComposerFade' in patch) applyComposerFade(hideComposerFade());
      if ('glassEffects' in patch || 'liquidGlassInput' in patch || 'liquidGlassMenus' in patch) applyLiquidGlass();
      if ('alwaysExpandMessages' in patch) applyExpandMessages(alwaysExpandMessages());
      if ('hideFeedback' in patch) applyFeedbackVisibility(hideFeedback());
      if ('hideTooltips' in patch) applyTooltipVisibility(hideTooltips());
      if ('hideGetApp' in patch) applyGetAppVisibility(hideGetApp());
      if ('hideActivity' in patch || 'hideLocation' in patch) applySidebarFooterVisibility();
      if ('showHigherLimits' in patch) applyHigherLimitsIndicator(showHigherLimits());
      if ('codeTheme' in patch) applyCodeTheme(codeTheme());
      if ('chatFont' in patch || 'chatFontSize' in patch || 'chatCustomFont' in patch
        || 'codeFont' in patch || 'codeFontSize' in patch || 'codeCustomFont' in patch) {
        applyFonts();
      }
      if ('model' in patch || 'thinking' in patch) queueDefaults();
    },
  };

  // Read only the choices Gemini actually renders for this account.
  async function showSettings() {
    if (window.webkit?.messageHandlers?.miniGemOpenSettings) {
      window.webkit.messageHandlers.miniGemOpenSettings.postMessage({});
      return;
    }
    await defaultsApplied;
    if (document.getElementById('gemini-defaults-dialog')) return;
    const deadline = Date.now() + 10000;
    const waitHere = async find => {
      while (Date.now() < deadline) {
        const value = find();
        if (value) return value;
        await sleep(100);
      }
      return null;
    };
    const button = await waitHere(picker);
    if (!button) {
      alert('Gemini defaults: model picker not found. Wait for Gemini to load and try again.');
      return;
    }
    const opened = button.getAttribute('aria-expanded') !== 'true';
    if (opened) setPickerOpen(button, true);
    const models = await waitHere(() => {
      const items = showModelOptions();
      return items.length ? items.map(el => ({
        name: label(el),
        description: (el.innerText || '').split('\n').map(s => s.trim()).filter(Boolean).join(' — '),
        disabled: el.getAttribute('aria-disabled') === 'true' || el.dataset.modeId?.startsWith('upsell_'),
      })) : null;
    });
    if (!models) {
      if (opened) setPickerOpen(button, false);
      alert('Gemini defaults: could not read the model picker.');
      return;
    }
    let levels = [];
    const submenu = [...document.querySelectorAll('[role="menuitem"]')]
      .find(el => visible(el) && el.getAttribute('value') === 'thinking_level');
    if (submenu) {
      let lastClick = 0;
      levels = await waitHere(() => {
        if (submenu.getAttribute('aria-expanded') !== 'true' && Date.now() - lastClick >= 300) {
          lastClick = Date.now();
          submenu.click();
        }
        const items = options().filter(el => !el.hasAttribute('data-mode-id'));
        return items.length ? items.map(el => ({
          name: label(el),
          disabled: el.getAttribute('aria-disabled') === 'true',
        })) : null;
      }) || [];
    }
    setPickerOpen(button, false);
    await waitHere(() => button.getAttribute('aria-expanded') !== 'true' && !options().length);

    const dialog = document.createElement('dialog');
    dialog.id = 'gemini-defaults-dialog';
    const style = document.createElement('style');
    style.textContent = `
      #gemini-defaults-dialog {
        box-sizing: border-box; width: min(440px, calc(100vw - 32px)); max-width: none; max-height: calc(100vh - 32px); overflow: auto;
        padding: 28px; border: 0; border-radius: 28px;
        color: var(--gem-sys-color--on-surface, #1f1f1f);
        background: var(--gem-sys-color--surface-container-high, #f0f4f9);
        box-shadow: 0 12px 36px rgba(0,0,0,.24);
        font: 400 14px/1.45 "Google Sans Flex", "Google Sans Text", "Google Sans", sans-serif;
      }
      #gemini-defaults-dialog::backdrop { background: rgba(0,0,0,.32); }
      #gemini-defaults-dialog h2 { margin: 0; font-size: 24px; line-height: 32px; font-weight: 500; }
      #gemini-defaults-dialog .intro { margin: 8px 0 24px; color: var(--gem-sys-color--on-surface-variant, #444746); }
      #gemini-defaults-dialog label { position: relative; display: block; margin: 18px 0; font-weight: 500; }
      #gemini-defaults-dialog label:has(select)::after {
        content: ""; position: absolute; right: 19px; bottom: 21px; width: 8px; height: 8px;
        border-right: 1.7px solid var(--gem-sys-color--on-surface-variant, #444746);
        border-bottom: 1.7px solid var(--gem-sys-color--on-surface-variant, #444746);
        transform: rotate(45deg); pointer-events: none;
      }
      #gemini-defaults-dialog select, #gemini-defaults-dialog input[type="number"], #gemini-defaults-dialog input[type="text"] {
        box-sizing: border-box; display: block; width: 100%; height: 48px; margin-top: 8px;
        appearance: none; padding: 0 44px 0 14px; font: 400 14px "Google Sans Flex", "Google Sans Text", "Google Sans", sans-serif;
        color: var(--gem-sys-color--on-surface, #1f1f1f);
        background: var(--gem-sys-color--surface-container-lowest, #fff);
        border: 1px solid var(--gem-sys-color--outline, #747775); border-radius: 12px; cursor: pointer;
      }
      #gemini-defaults-dialog select:focus, #gemini-defaults-dialog input[type="number"]:focus, #gemini-defaults-dialog input[type="text"]:focus { outline: none; }
      #gemini-defaults-dialog select:focus-visible, #gemini-defaults-dialog input[type="number"]:focus-visible, #gemini-defaults-dialog input[type="text"]:focus-visible {
        border-color: var(--gem-sys-color--on-surface-variant, #444746);
        box-shadow: inset 0 0 0 1px var(--gem-sys-color--on-surface-variant, #444746);
      }
      #gemini-defaults-dialog button:focus-visible {
        outline: 2px solid var(--gem-sys-color--primary, #0b57d0); outline-offset: 2px;
      }
      #gemini-defaults-dialog .note { margin: 20px 0 0; font-size: 12px; line-height: 18px; color: var(--gem-sys-color--on-surface-variant, #444746); }
      #gemini-defaults-dialog .font-row { display: grid; grid-template-columns: minmax(0, 1fr) 105px; gap: 12px; }
      #gemini-defaults-dialog .font-row label { min-width: 0; }
      #gemini-defaults-dialog .font-row input { padding-right: 10px; }
      #gemini-defaults-dialog .toggle { display: flex; align-items: center; gap: 10px; }
      #gemini-defaults-dialog .toggle input { width: 18px; height: 18px; accent-color: var(--gem-sys-color--primary, #0b57d0); }
      #gemini-defaults-dialog input:disabled { opacity: .5; cursor: not-allowed; }
      #gemini-defaults-dialog .actions { display: flex; justify-content: flex-end; gap: 8px; margin-top: 24px; }
      #gemini-defaults-dialog button { min-height: 40px; padding: 0 24px; border: 0; border-radius: 999px; font: 500 14px "Google Sans Flex", "Google Sans Text", "Google Sans", sans-serif; cursor: pointer; }
      #gemini-defaults-dialog .cancel { background: transparent; color: var(--gem-sys-color--primary, #0b57d0); }
      #gemini-defaults-dialog .cancel:hover { background: color-mix(in srgb, var(--gem-sys-color--primary, #0b57d0) 8%, transparent); }
      #gemini-defaults-dialog .save { background: var(--gem-sys-color--primary, #0b57d0); color: var(--gem-sys-color--on-primary, #fff); }
      #gemini-defaults-dialog .save:hover { filter: brightness(.93); }
    `;
    const heading = document.createElement('h2');
    heading.textContent = 'Gemini defaults';
    const intro = document.createElement('p');
    intro.className = 'intro';
    intro.textContent = 'Customize chat defaults and appearance.';
    dialog.append(style, heading, intro);
    const addSelect = (title, items, current, defaultLabel = 'Use Gemini’s default') => {
      const wrapper = document.createElement('label');
      wrapper.append(document.createTextNode(title));
      const select = document.createElement('select');
      select.className = 'choice';
      select.add(new Option(defaultLabel, ''));
      for (const item of items) {
        const option = new Option(item.description || item.name, item.name);
        option.disabled = !!item.disabled;
        select.add(option);
      }
      if (current && !items.some(item => item.name === current)) {
        const missing = new Option(`${current} (not currently available)`, current);
        missing.disabled = true;
        select.add(missing);
      }
      select.value = current;
      wrapper.append(select);
      dialog.append(wrapper);
      return select;
    };
    const modelSelect = addSelect('Default model', models, model());
    const thinkingSelect = addSelect('Default thinking level', levels, thinking());
    const themeSelect = addSelect('Code block theme', [
      { name: 'auto', description: 'Auto (follow Gemini theme)' },
      ...Object.values(CODE_THEMES).map(theme => ({ name: theme.id, description: theme.label })),
    ], codeTheme());
    const tableSelect = addSelect('Table style', [
      { name: 'beaver', description: 'Improved' },
    ], tableStyle(), 'Google Vanilla');
    const addFontSettings = (kind, choices, labels, defaultFont, defaultSize) => {
      const prefix = kind === 'chat' ? 'Chat' : 'Code';
      const family = addSelect(`${prefix} font`, [
        ...Object.keys(choices).map(name => ({ name, description: labels[name] })),
        { name: 'custom', description: 'Custom font…' },
      ], GM_getValue(`${kind}Font`, defaultFont), kind === 'code' ? 'Gemini native (Google Sans Code)' : 'Gemini native');
      const row = document.createElement('div');
      row.className = 'font-row';
      row.append(family.parentElement);
      const sizeLabel = document.createElement('label');
      sizeLabel.append(document.createTextNode(`${prefix} size (px)`));
      const size = document.createElement('input');
      size.type = 'number';
      size.min = '10';
      size.max = '30';
      size.step = '1';
      size.required = true;
      size.value = String(fontSize(`${kind}FontSize`, defaultSize));
      sizeLabel.append(size);
      row.append(sizeLabel);
      dialog.append(row);
      const customLabel = document.createElement('label');
      customLabel.append(document.createTextNode(`Custom ${kind} font family`));
      const custom = document.createElement('input');
      custom.type = 'text';
      custom.placeholder = 'Font name or CSS font stack';
      custom.value = GM_getValue(`${kind}CustomFont`, '');
      customLabel.append(custom);
      dialog.append(customLabel);
      const showCustom = () => { customLabel.style.display = family.value === 'custom' ? 'block' : 'none'; };
      family.addEventListener('change', showCustom);
      showCustom();
      return { kind, family, size, custom };
    };
    const chatFontControls = addFontSettings('chat', chatFonts, chatFontLabels, '', 16);
    const codeFontControls = addFontSettings('code', codeFonts, codeFontLabels, 'default', 12);
    const toggleLabel = document.createElement('label');
    toggleLabel.className = 'toggle';
    const widthEnabled = document.createElement('input');
    widthEnabled.type = 'checkbox';
    widthEnabled.checked = widerResponses();
    toggleLabel.append(widthEnabled, document.createTextNode('Use wider responses'));
    dialog.append(toggleLabel);
    const widthLabel = document.createElement('label');
    widthLabel.append(document.createTextNode('Response width (%)'));
    const widthInput = document.createElement('input');
    widthInput.type = 'number';
    widthInput.min = '40';
    widthInput.max = '100';
    widthInput.step = '1';
    widthInput.required = true;
    widthInput.disabled = !widthEnabled.checked;
    widthEnabled.onchange = () => { widthInput.disabled = !widthEnabled.checked; };
    widthInput.value = String(responseWidth());
    widthLabel.append(widthInput);
    dialog.append(widthLabel);
    const fadeLabel = document.createElement('label');
    fadeLabel.className = 'toggle';
    const fadeEnabled = document.createElement('input');
    fadeEnabled.type = 'checkbox';
    fadeEnabled.checked = hideComposerFade();
    fadeLabel.append(fadeEnabled, document.createTextNode('Remove bottom fade'));
    dialog.append(fadeLabel);
    const masterGlassLabel = document.createElement('label');
    masterGlassLabel.className = 'toggle';
    const masterGlassEnabled = document.createElement('input');
    masterGlassEnabled.type = 'checkbox';
    masterGlassEnabled.checked = glassEffectsEnabled();
    masterGlassLabel.append(masterGlassEnabled, document.createTextNode('Liquid glass effects'));
    dialog.append(masterGlassLabel);
    const glassLabel = document.createElement('label');
    glassLabel.className = 'toggle';
    const glassEnabled = document.createElement('input');
    glassEnabled.type = 'checkbox';
    glassEnabled.checked = readPref('liquidGlassInput', true);
    glassLabel.append(glassEnabled, document.createTextNode('Liquid glass input bar and scroll button'));
    dialog.append(glassLabel);
    const menuGlassLabel = document.createElement('label');
    menuGlassLabel.className = 'toggle';
    const menuGlassEnabled = document.createElement('input');
    menuGlassEnabled.type = 'checkbox';
    menuGlassEnabled.checked = readPref('liquidGlassMenus', true);
    menuGlassLabel.append(menuGlassEnabled, document.createTextNode('Liquid glass menus'));
    dialog.append(menuGlassLabel);
    glassEnabled.disabled = !masterGlassEnabled.checked;
    menuGlassEnabled.disabled = !masterGlassEnabled.checked;
    const expandLabel = document.createElement('label');
    expandLabel.className = 'toggle';
    const expandEnabled = document.createElement('input');
    expandEnabled.type = 'checkbox';
    expandEnabled.checked = alwaysExpandMessages();
    expandLabel.append(expandEnabled, document.createTextNode('Always expand user messages'));
    dialog.append(expandLabel);
    const feedbackLabel = document.createElement('label');
    feedbackLabel.className = 'toggle';
    const feedbackHidden = document.createElement('input');
    feedbackHidden.type = 'checkbox';
    feedbackHidden.checked = hideFeedback();
    feedbackLabel.append(feedbackHidden, document.createTextNode('Hide good/bad response buttons'));
    dialog.append(feedbackLabel);
    const tooltipLabel = document.createElement('label');
    tooltipLabel.className = 'toggle';
    const tooltipsHidden = document.createElement('input');
    tooltipsHidden.type = 'checkbox';
    tooltipsHidden.checked = hideTooltips();
    tooltipLabel.append(tooltipsHidden, document.createTextNode('Hide hover tooltips'));
    dialog.append(tooltipLabel);
    const getAppLabel = document.createElement('label');
    getAppLabel.className = 'toggle';
    const getAppHidden = document.createElement('input');
    getAppHidden.type = 'checkbox';
    getAppHidden.checked = hideGetApp();
    getAppLabel.append(getAppHidden, document.createTextNode('Hide “Get app” button'));
    dialog.append(getAppLabel);
    const activityLabel = document.createElement('label');
    activityLabel.className = 'toggle';
    const activityHidden = document.createElement('input');
    activityHidden.type = 'checkbox';
    activityHidden.checked = hideActivity();
    activityLabel.append(activityHidden, document.createTextNode('Hide sidebar Activity button'));
    dialog.append(activityLabel);
    const locationLabel = document.createElement('label');
    locationLabel.className = 'toggle';
    const locationHidden = document.createElement('input');
    locationHidden.type = 'checkbox';
    locationHidden.checked = hideLocation();
    locationLabel.append(locationHidden, document.createTextNode('Hide sidebar location info'));
    dialog.append(locationLabel);
    const higherLimitsLabel = document.createElement('label');
    higherLimitsLabel.className = 'toggle';
    const higherLimitsEnabled = document.createElement('input');
    higherLimitsEnabled.type = 'checkbox';
    higherLimitsEnabled.checked = showHigherLimits();
    higherLimitsLabel.append(higherLimitsEnabled, document.createTextNode('Show higher limits indicator (🔥 12–10 pm PT)'));
    dialog.append(higherLimitsLabel);
    const note = document.createElement('p');
    note.textContent = 'Appearance changes preview immediately; Save keeps them. Model and thinking defaults apply to new chats. Save also applies the thinking setting to this chat.';
    note.className = 'note';
    dialog.append(note);
    previewPrefs = Object.create(null);
    themeSelect.addEventListener('change', () => {
      previewPrefs.codeTheme = themeSelect.value;
      applyCodeTheme(themeSelect.value);
    });
    tableSelect.addEventListener('change', () => {
      previewPrefs.tableStyle = tableSelect.value;
      applyTableStyle(tableSelect.value);
    });
    for (const control of [chatFontControls, codeFontControls]) {
      const previewFont = () => {
        const custom = control.custom.value.trim();
        if (control.family.value !== 'custom' || (custom && CSS.supports('font-family', custom))) {
          previewPrefs[`${control.kind}Font`] = control.family.value;
          previewPrefs[`${control.kind}CustomFont`] = custom;
        }
        if (control.size.checkValidity()) previewPrefs[`${control.kind}FontSize`] = control.size.valueAsNumber;
        applyFonts();
      };
      control.family.addEventListener('change', previewFont);
      control.size.addEventListener('input', previewFont);
      control.custom.addEventListener('input', previewFont);
    }
    const previewWidth = () => {
      previewPrefs.widerResponses = widthEnabled.checked;
      if (widthInput.checkValidity()) previewPrefs.responseWidth = widthInput.valueAsNumber;
      applyResponseWidth(widerResponses(), responseWidth());
      applyTableStyle(tableStyle());
    };
    widthEnabled.addEventListener('change', previewWidth);
    widthInput.addEventListener('input', previewWidth);
    const previewToggle = (control, key, apply) => control.addEventListener('change', () => {
      previewPrefs[key] = control.checked;
      apply(control.checked);
    });
    previewToggle(fadeEnabled, 'hideComposerFade', applyComposerFade);
    previewToggle(masterGlassEnabled, 'glassEffects', () => {
      glassEnabled.disabled = !masterGlassEnabled.checked;
      menuGlassEnabled.disabled = !masterGlassEnabled.checked;
      applyLiquidGlass();
    });
    previewToggle(glassEnabled, 'liquidGlassInput', applyLiquidGlass);
    previewToggle(menuGlassEnabled, 'liquidGlassMenus', applyLiquidGlass);
    previewToggle(expandEnabled, 'alwaysExpandMessages', applyExpandMessages);
    previewToggle(feedbackHidden, 'hideFeedback', applyFeedbackVisibility);
    previewToggle(tooltipsHidden, 'hideTooltips', applyTooltipVisibility);
    previewToggle(getAppHidden, 'hideGetApp', applyGetAppVisibility);
    previewToggle(activityHidden, 'hideActivity', applySidebarFooterVisibility);
    previewToggle(locationHidden, 'hideLocation', applySidebarFooterVisibility);
    previewToggle(higherLimitsEnabled, 'showHigherLimits', applyHigherLimitsIndicator);
    const actions = document.createElement('div');
    actions.className = 'actions';
    const cancel = document.createElement('button');
    cancel.textContent = 'Cancel';
    cancel.type = 'button';
    cancel.className = 'cancel';
    cancel.onclick = () => dialog.close();
    const save = document.createElement('button');
    save.textContent = 'Save';
    save.type = 'button';
    save.className = 'save';
    save.onclick = () => {
      if (widthEnabled.checked && !widthInput.reportValidity()) return;
      for (const control of [chatFontControls, codeFontControls]) {
        if (!control.size.reportValidity()) return;
        const custom = control.custom.value.trim();
        control.custom.setCustomValidity(control.family.value === 'custom' && (!custom || !CSS.supports('font-family', custom)) ? 'Enter a valid font family.' : '');
        if (control.family.value === 'custom' && !control.custom.reportValidity()) return;
      }
      const width = widthEnabled.checked ? widthInput.valueAsNumber : responseWidth();
      GM_setValue('widerResponses', widthEnabled.checked);
      GM_setValue('responseWidth', width);
      applyResponseWidth(widthEnabled.checked, width);
      GM_setValue('tableStyle', tableSelect.value);
      applyTableStyle(tableSelect.value);
      GM_setValue('hideComposerFade', fadeEnabled.checked);
      applyComposerFade(fadeEnabled.checked);
      GM_setValue('hideFeedback', feedbackHidden.checked);
      applyFeedbackVisibility(feedbackHidden.checked);
      GM_setValue('hideTooltips', tooltipsHidden.checked);
      applyTooltipVisibility(tooltipsHidden.checked);
      GM_setValue('hideGetApp', getAppHidden.checked);
      applyGetAppVisibility(getAppHidden.checked);
      GM_setValue('hideActivity', activityHidden.checked);
      GM_setValue('hideLocation', locationHidden.checked);
      applySidebarFooterVisibility();
      GM_setValue('showHigherLimits', higherLimitsEnabled.checked);
      applyHigherLimitsIndicator(higherLimitsEnabled.checked);
      GM_setValue('alwaysExpandMessages', expandEnabled.checked);
      applyExpandMessages(expandEnabled.checked);
      GM_setValue('glassEffects', masterGlassEnabled.checked);
      GM_setValue('liquidGlassInput', glassEnabled.checked);
      GM_setValue('liquidGlassMenus', menuGlassEnabled.checked);
      applyLiquidGlass();
      GM_setValue('codeTheme', themeSelect.value);
      applyCodeTheme(themeSelect.value);
      for (const control of [chatFontControls, codeFontControls]) {
        GM_setValue(`${control.kind}Font`, control.family.value);
        GM_setValue(`${control.kind}FontSize`, control.size.valueAsNumber);
        GM_setValue(`${control.kind}CustomFont`, control.custom.value.trim());
      }
      applyFonts();
      GM_setValue('model', modelSelect.value);
      GM_setValue('thinking', thinkingSelect.value);
      dialog.close();
      queueDefaults();
    };
    actions.append(cancel, save);
    dialog.append(actions);
    dialog.addEventListener('close', () => {
      previewPrefs = null;
      applyResponseWidth(widerResponses(), responseWidth());
      applyTableStyle(tableStyle());
      applyComposerFade(hideComposerFade());
      applyLiquidGlass();
      applyExpandMessages(alwaysExpandMessages());
      applyFeedbackVisibility(hideFeedback());
      applyTooltipVisibility(hideTooltips());
      applyGetAppVisibility(hideGetApp());
      applySidebarFooterVisibility();
      applyHigherLimitsIndicator(showHigherLimits());
      applyCodeTheme(codeTheme());
      applyFonts();
      dialog.remove();
    }, { once: true });
    document.body.append(dialog);
    dialog.showModal();
  }
  chrome.runtime.onMessage.addListener(message => {
    if (message?.type === 'gemini-refined:open-settings') void showSettings();
  });

  const buildSettingsMenuIcon = () => {
    const ns = 'http://www.w3.org/2000/svg';
    const svg = document.createElementNS(ns, 'svg');
    svg.setAttribute('viewBox', '0 0 24 24');
    svg.setAttribute('width', '20');
    svg.setAttribute('height', '20');
    svg.setAttribute('fill', 'none');
    svg.setAttribute('stroke', 'currentColor');
    svg.setAttribute('stroke-width', '1.7');
    svg.setAttribute('stroke-linecap', 'round');
    svg.setAttribute('stroke-linejoin', 'round');
    for (const [x1, y1, x2, y2] of [[4, 7, 20, 7], [4, 12, 20, 12], [4, 17, 20, 17]]) {
      const line = document.createElementNS(ns, 'line');
      line.setAttribute('x1', String(x1));
      line.setAttribute('y1', String(y1));
      line.setAttribute('x2', String(x2));
      line.setAttribute('y2', String(y2));
      svg.append(line);
    }
    for (const [cx, cy] of [[9, 7], [15, 12], [11, 17]]) {
      const circle = document.createElementNS(ns, 'circle');
      circle.setAttribute('cx', String(cx));
      circle.setAttribute('cy', String(cy));
      circle.setAttribute('r', '2');
      circle.setAttribute('fill', 'var(--gem-sys-color--surface, #fff)');
      svg.append(circle);
    }
    return svg;
  };
  const settingsMenuSignature = /\b(?:usage limits|manage subscription|personal context|media watermark|developer mode|keyboard shortcuts|data (?:and|&) privacy|send feedback)\b/i;
  const isSettingsMenu = menu => {
    if (!menu || menu.querySelector('[data-mode-id]')) return false;
    if (menu.matches('.desktop-settings-menu')) return true;
    const text = menu.innerText || menu.textContent || '';
    if (!settingsMenuSignature.test(text)) return false;
    const hasPrefsOrPrivacy = /\b(?:preferences|data (?:and|&) privacy|account)\b/i.test(text);
    const itemCount = menu.querySelectorAll('[role="menuitem"], gem-menu-item').length;
    return hasPrefsOrPrivacy && itemCount >= 3;
  };
  const closeSettingsMenu = menu => {
    const esc = () => new KeyboardEvent('keydown', { key: 'Escape', code: 'Escape', keyCode: 27, which: 27, bubbles: true });
    menu.dispatchEvent(esc());
    document.dispatchEvent(esc());
    document.querySelector('.cdk-overlay-backdrop')?.click();
    const trigger = document.querySelector('[aria-expanded="true"][aria-controls="' + CSS.escape(menu.id || '') + '"]')
      || document.querySelector('.mavatar-settings-button [aria-expanded="true"], [data-test-id="settings-and-help-button"][aria-expanded="true"]');
    if (trigger) trigger.dispatchEvent(esc());
  };
  const settingsUpsellStyle = document.createElement('style');
  settingsUpsellStyle.textContent = '[data-minigem-hide-upsell="1"] { display: none !important; }';
  document.head.append(settingsUpsellStyle);

  const hideSettingsUpgradeUpsell = menu => {
    if (!menu || !isSettingsMenu(menu)) return;
    const scope = menu.closest('.cdk-overlay-pane, [popover]') || menu;
    const candidates = scope.querySelectorAll('a, button, [role="menuitem"], gem-menu-item, [class*="upsell"], [data-test-id*="upsell"]');
    for (const el of candidates) {
      if (el.hasAttribute('data-minigem-hide-upsell')) continue;
      const text = (el.textContent || '').replace(/\s+/g, ' ').trim();
      if (!/\bupgrade\s+to\s+google\s+ai\b/i.test(text) && !/^upgrade\s+to\s+(?:gemini\s+advanced|google\s+ai)\b/i.test(text)) continue;
      // Walk up through tight single-child wrappers inside the settings overlay so no empty footer padding remains
      let target = el;
      let cur = el.parentElement;
      while (cur && cur !== scope && cur !== menu && !cur.matches('.mat-mdc-menu-content, gem-menu, [role="menu"]')) {
        const otherItems = [...cur.querySelectorAll('a, button, [role="menuitem"], gem-menu-item')]
          .filter(n => n !== el && !el.contains(n) && !n.hasAttribute('data-minigem-hide-upsell'));
        if (otherItems.length > 0) break;
        target = cur;
        cur = cur.parentElement;
      }
      target.setAttribute('data-minigem-hide-upsell', '1');
      // Also hide a trailing/leading divider immediately adjacent to an otherwise-empty upsell footer
      const prev = target.previousElementSibling;
      if (prev && prev.matches('hr, mat-divider, .mat-divider, [role="separator"]') && !target.nextElementSibling) {
        prev.setAttribute('data-minigem-hide-upsell', '1');
      }
    }
  };

  const injectSettingsMenuItem = menu => {
    if (!visible(menu) || !isSettingsMenu(menu)) return;
    hideSettingsUpgradeUpsell(menu);
    if (menu.querySelector('[data-gemini-refined-settings-item]')) return;
    const isMatMenu = menu.matches('.mat-mdc-menu-panel');
    const container = (isMatMenu && menu.querySelector('.mat-mdc-menu-content')) || menu;
    const item = document.createElement('button');
    item.type = 'button';
    item.setAttribute('role', 'menuitem');
    item.setAttribute('tabindex', '0');
    item.setAttribute('data-gemini-refined-settings-item', 'true');
    const iconWrap = document.createElement('span');
    iconWrap.className = 'gr-settings-icon';
    iconWrap.setAttribute('aria-hidden', 'true');
    iconWrap.append(buildSettingsMenuIcon());
    if (isMatMenu) {
      item.className = 'mat-mdc-menu-item mat-focus-indicator lm-enabled lm-menu-item-theme';
      const textSpan = document.createElement('span');
      textSpan.className = 'mat-mdc-menu-item-text';
      const badgeWrap = document.createElement('div');
      badgeWrap.className = 'menu-entry-with-badge';
      const labelSpan = document.createElement('span');
      labelSpan.className = 'gds-body-s gem-menu-item-label';
      labelSpan.textContent = 'Settings';
      badgeWrap.append(labelSpan);
      textSpan.append(iconWrap, badgeWrap);
      item.append(textSpan);
    } else {
      item.className = 'gr-gem-menu-item';
      const labelSpan = document.createElement('span');
      labelSpan.className = 'gr-settings-label';
      labelSpan.textContent = 'Settings';
      // Match sibling gem-menu-item spacing and typography dynamically.
      const sibling = container.querySelector('gem-menu-item, [role="menuitem"]');
      const siblingBox = sibling?.querySelector('gem-menu-item-content') || sibling;
      const siblingLabel = sibling?.querySelector('.label, .gem-menu-item-label') || siblingBox;
      if (siblingBox && siblingBox.getBoundingClientRect().height > 0) {
        const cs = getComputedStyle(siblingBox);
        item.style.padding = cs.padding;
        item.style.borderRadius = cs.borderRadius;
        item.style.minHeight = cs.minHeight !== 'auto' && cs.minHeight !== '0px' ? cs.minHeight : `${Math.round(siblingBox.getBoundingClientRect().height)}px`;
        if (cs.gap && cs.gap !== 'normal') {
          item.style.gap = cs.gap;
          iconWrap.style.marginRight = '0';
        }
      }
      if (siblingLabel) {
        const lcs = getComputedStyle(siblingLabel);
        labelSpan.style.fontFamily = lcs.fontFamily;
        labelSpan.style.fontSize = lcs.fontSize;
        labelSpan.style.fontWeight = lcs.fontWeight;
        labelSpan.style.lineHeight = lcs.lineHeight;
        labelSpan.style.color = lcs.color;
      }
      item.append(iconWrap, labelSpan);
    }
    item.addEventListener('click', event => {
      event.preventDefault();
      event.stopPropagation();
      closeSettingsMenu(menu);
      setTimeout(() => void showSettings(), 60);
    });
    const menuItems = [...container.querySelectorAll('gem-menu-item, [role="menuitem"]')];
    const afterAnchor = menuItems.find(el => /\bkeyboard shortcuts\b/i.test(el.textContent || ''))
      || menuItems.find(el => /\bdeveloper mode\b/i.test(el.textContent || ''))
      || menuItems.find(el => /\btheme\b/i.test(el.textContent || ''));
    const afterTarget = afterAnchor?.closest('.nested-menu-item-wrapper') || afterAnchor;
    if (afterTarget && container.contains(afterTarget)) {
      afterTarget.insertAdjacentElement('afterend', item);
      return;
    }
    const headers = [...container.querySelectorAll('.settings-menu-section-header, .gem-menu-header, [role="presentation"]')];
    const dataHeader = headers.find(h => /^\s*data\s*(?:&|and)\s*privacy\s*$/i.test(h.textContent || ''));
    if (dataHeader) dataHeader.insertAdjacentElement('beforebegin', item);
    else container.append(item);
  };
  const hideOpenInMacAppItem = menu => {
    if (!menu) return;
    for (const el of menu.querySelectorAll('gem-menu-item, [role="menuitem"], button, a')) {
      if (el.hasAttribute('data-minigem-hide-upsell')) continue;
      const clone = el.cloneNode(true);
      clone.querySelectorAll('mat-icon, svg, .cdk-visually-hidden, .sr-only').forEach(n => n.remove());
      const text = (clone.textContent || '').replace(/\s+/g, ' ').trim();
      if (!/^open\s+in\s+(?:mac|desktop)\s+app$/i.test(text)) continue;
      let target = el;
      let cur = el.parentElement;
      while (cur && cur !== menu && !cur.matches('.mat-mdc-menu-content, gem-menu, [role="menu"]')) {
        const otherItems = [...cur.querySelectorAll('gem-menu-item, [role="menuitem"], button, a')]
          .filter(n => n !== el && !el.contains(n) && !n.hasAttribute('data-minigem-hide-upsell'));
        if (otherItems.length > 0) break;
        target = cur;
        cur = cur.parentElement;
      }
      target.setAttribute('data-minigem-hide-upsell', '1');
    }
  };

  let settingsMenuFrame = 0;
  const syncSettingsMenus = () => {
    settingsMenuFrame = 0;
    const menus = new Set(document.querySelectorAll('.cdk-overlay-pane [role="menu"], .mat-mdc-menu-panel, gem-menu[role="menu"]'));
    try {
      document.querySelectorAll('[popover]:popover-open').forEach(p => menus.add(p));
    } catch (_) {}
    for (const menu of menus) {
      hideOpenInMacAppItem(menu);
      injectSettingsMenuItem(menu);
    }
  };
  const scheduleSettingsMenuSync = () => {
    if (!settingsMenuFrame) settingsMenuFrame = requestAnimationFrame(syncSettingsMenus);
  };
  const settingsMenuObserver = new MutationObserver(records => {
    const relevant = records.some(record => {
      if (record.type === 'attributes') return record.target.matches('[role="menu"]');
      if (record.target.nodeType === Node.ELEMENT_NODE && record.target.closest('[role="menu"]')) return true;
      return [...record.addedNodes].some(node =>
        node.nodeType === Node.ELEMENT_NODE &&
        (node.matches('[role="menu"], .cdk-overlay-pane, gem-menu-item') || node.querySelector('[role="menu"], gem-menu-item')));
    });
    if (relevant) scheduleSettingsMenuSync();
  });
  settingsMenuObserver.observe(document.body, { childList: true, subtree: true, attributes: true, attributeFilter: ['data-visible'] });
  syncSettingsMenus();

  async function apply(key) {
    if (routeKey() !== key) return;
    const desiredModel = newChat() ? model() : '';
    const desiredThinking = thinking();
    if (!desiredModel && !desiredThinking) return;
    const waitFor = async (find, deadline) => {
      while (Date.now() < deadline && routeKey() === key) {
        const result = find();
        if (result) return result;
        await sleep(100);
      }
      return null;
    };
    const deadline = Date.now() + 15000;
    let button = await waitFor(picker, deadline);
    if (!button) return;
    // Do not interfere with a menu the user already opened.
    if (button.getAttribute('aria-expanded') === 'true') return;
    // Keep Gemini's menus laid out and clickable, but invisible while applying defaults.
    const conceal = document.createElement('style');
    conceal.textContent = 'bard-mode-switcher .cdk-overlay-popover { opacity: 0 !important; }';
    document.head.append(conceal);
    try {
      let lastOpenAttempt = 0;
      if (!await waitFor(() => {
        const current = picker();
        if (current && current.getAttribute('aria-expanded') !== 'true' && Date.now() - lastOpenAttempt >= 300) {
          lastOpenAttempt = Date.now();
          setPickerOpen(current, true);
        }
        return showModelOptions().length;
      }, deadline)) return;

      if (desiredModel) {
        const choice = options().find(el => el.hasAttribute('data-mode-id') && matchesModel(el, desiredModel));
        if (!choice || choice.getAttribute('aria-disabled') === 'true' || choice.dataset.modeId?.startsWith('upsell_')) {
          console.warn('[Gemini defaults] Model unavailable:', desiredModel);
          return;
        }
        if (choice.getAttribute('aria-checked') !== 'true') {
          choice.click();
          button = await waitFor(picker, deadline);
          if (!button) return;
          await waitFor(() => button.getAttribute('aria-expanded') !== 'true', deadline);
          lastOpenAttempt = 0;
          if (!await waitFor(() => {
            const current = picker();
            if (current && current.getAttribute('aria-expanded') !== 'true' && Date.now() - lastOpenAttempt >= 300) {
              lastOpenAttempt = Date.now();
              setPickerOpen(current, true);
            }
            return showModelOptions().some(el => el.getAttribute('aria-checked') === 'true' && matchesModel(el, desiredModel));
          }, deadline)) {
            console.warn('[Gemini defaults] Could not confirm model:', desiredModel);
            return;
          }
        }
      }
      if (desiredThinking) {
        const submenu = await waitFor(() => [...document.querySelectorAll('[role="menuitem"]')].find(el => visible(el) && el.getAttribute('value') === 'thinking_level'), deadline);
        if (!submenu) {
          console.warn('[Gemini defaults] Thinking level unavailable for this model.');
          return;
        }
        let lastSubClick = 0;
        const levelOptions = await waitFor(() => {
          if (submenu.getAttribute('aria-expanded') !== 'true' && Date.now() - lastSubClick >= 300) {
            lastSubClick = Date.now();
            submenu.click();
          }
          const items = options().filter(el => !el.hasAttribute('data-mode-id'));
          return items.length ? items : null;
        }, deadline);
        const choice = levelOptions && matching(levelOptions, desiredThinking);
        if (!choice || choice.getAttribute('aria-disabled') === 'true') {
          console.warn('[Gemini defaults] Thinking level unavailable:', desiredThinking);
          return;
        }
        if (choice.getAttribute('aria-checked') !== 'true') {
          choice.click();
          // Let Gemini commit the selection before dismissing its menu.
          await waitFor(() => picker()?.getAttribute('aria-expanded') !== 'true', deadline);
        }
      }
    } finally {
      if (routeKey() === key) setPickerOpen(picker(), false);
      const closeDeadline = Date.now() + 1000;
      while (options().length && Date.now() < closeDeadline) {
        await sleep(25);
      }
      conceal.remove();
    }
  }

  let defaultsApplied = Promise.resolve();
  function queueDefaults() {
    const key = routeKey();
    defaultsApplied = defaultsApplied.then(() => apply(key));
  }

  const sendUrlQuery = () => {
    let url;
    try { url = new URL(location.href); } catch { return; }
    const query = url.searchParams.get('q');
    if (query === null || !query.trim()) return;
    const prompt = query.trim();
    const stripQuery = () => {
      const current = new URL(location.href);
      if (current.searchParams.has('q')) {
        current.searchParams.delete('q');
        history.replaceState(history.state, '', current);
      }
    };
    stripQuery();
    const deadline = Date.now() + 15000;
    const trySend = async () => {
      const box = document.querySelector('[aria-label="Enter a prompt for Gemini"]');
      if (!box) {
        if (Date.now() < deadline) setTimeout(trySend, 100);
        return;
      }
      await defaultsApplied.catch(() => {});
      await sleep(200);
      box.focus();
      box.textContent = '';
      box.textContent = prompt;
      box.dispatchEvent(new InputEvent('input', { bubbles: true, inputType: 'insertText', data: prompt }));
      const pressSend = () => {
        const button = document.querySelector('button[aria-label="Send message"]');
        if (button && !button.disabled) {
          button.click();
          const cleanup = setInterval(stripQuery, 200);
          setTimeout(() => clearInterval(cleanup), 10000);
        }
        else if (Date.now() < deadline) setTimeout(pressSend, 100);
      };
      pressSend();
    };
    setTimeout(trySend, 250);
  };
  sendUrlQuery();

  let previousRoute = null;
  function checkRoute() {
    const key = routeKey();
    if (key !== previousRoute) {
      previousRoute = key;
      if (newChat()) queueDefaults();
    }
  }
  checkRoute();
  setInterval(checkRoute, 500);
})();
