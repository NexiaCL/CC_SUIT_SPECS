// Contract test of the canonical design token file (change tenantadmin-stitch-design-tokens).
//   node --test docs/design/design-tokens.test.mjs
// The file is read from the CSS next to this test, or from the path in TOKENS_FILE (used by the application copies).
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const file = resolve(process.env.TOKENS_FILE ?? join(here, 'design-tokens.css'));
const css = readFileSync(file, 'utf8');

// Selectors that open each theme block, in the order the file declares them.
const LIGHT = ':root {';
const DARK_SYSTEM = ':root:not([data-theme="light"]) {';
const DARK_MANUAL = ':root[data-theme="dark"] {';

function block(opening) {
  const start = css.indexOf(opening);
  assert.notEqual(start, -1, `missing block: ${opening}`);
  const end = css.indexOf('}', start);
  const declarations = new Map();
  for (const match of css.slice(start + opening.length, end).matchAll(/--([a-z0-9-]+):\s*([^;]+);/g)) {
    declarations.set(match[1], match[2].trim());
  }
  return declarations;
}

const colours = (map) => new Map([...map].filter(([name]) => name.startsWith('color-')));

function luminance(hex) {
  const channels = [1, 3, 5].map((index) => parseInt(hex.slice(index, index + 2), 16) / 255);
  const [r, g, b] = channels.map((c) => (c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4));
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

export function contrast(foreground, background) {
  const [light, dark] = [luminance(foreground), luminance(background)].sort((a, b) => b - a);
  return (light + 0.05) / (dark + 0.05);
}

// [text role, background role, minimum ratio]. 4.5 for text, 3 for the outline that bounds a control.
const PAIRS = [
  ['on-surface', 'surface', 4.5],
  ['on-surface', 'surface-container-lowest', 4.5],
  ['on-surface', 'surface-container-low', 4.5],
  ['on-surface', 'surface-container', 4.5],
  ['on-surface-variant', 'surface', 4.5],
  ['on-surface-variant', 'surface-container', 4.5],
  ['on-background', 'background', 4.5],
  ['inverse-on-surface', 'inverse-surface', 4.5],
  ['primary', 'surface', 4.5],
  ['on-primary', 'primary', 4.5],
  ['on-primary-container', 'primary-container', 4.5],
  ['on-secondary-container', 'secondary-container', 4.5],
  ['on-tertiary-container', 'tertiary-container', 4.5],
  ['error', 'surface', 4.5],
  ['on-error', 'error', 4.5],
  ['on-error-container', 'error-container', 4.5],
  ['success', 'surface', 4.5],
  ['on-success', 'success', 4.5],
  ['on-success-container', 'success-container', 4.5],
  ['warning', 'surface', 4.5],
  ['on-warning', 'warning', 4.5],
  ['on-warning-container', 'warning-container', 4.5],
  ['neutral', 'surface', 4.5],
  ['on-neutral', 'neutral', 4.5],
  ['on-neutral-container', 'neutral-container', 4.5],
  ['success', 'success-container', 4.5],
  ['warning', 'warning-container', 4.5],
  ['error', 'error-container', 4.5],
  ['neutral', 'neutral-container', 4.5],
  ['outline', 'surface', 3],
  // Layout pairs (change tenantadmin-stitch-layout): sidebar, active item, cards.
  ['on-primary', 'primary-container', 4.5],
  ['primary', 'secondary-container', 4.5],
  ['on-surface-variant', 'surface-container-low', 4.5],
  ['primary', 'surface-container-lowest', 4.5],
  ['error', 'surface-container-lowest', 4.5],
];

test('both themes define the same colour roles', () => {
  const light = [...colours(block(LIGHT)).keys()].sort();
  const dark = [...colours(block(DARK_SYSTEM)).keys()].sort();
  assert.deepEqual(dark, light);
});

test('the system dark block and the manual dark block are identical', () => {
  assert.deepEqual([...block(DARK_MANUAL)], [...block(DARK_SYSTEM)]);
});

test('the file declares colour-scheme, the font and the radius', () => {
  assert.match(css, /color-scheme:\s*light/);
  assert.match(css, /color-scheme:\s*dark/);
  assert.ok(block(LIGHT).get('font-sans')?.startsWith('Inter'));
  assert.equal(block(LIGHT).get('radius-md'), '0.5rem');
});

test('Stitch anchor values', () => {
  const light = block(LIGHT);
  const dark = block(DARK_SYSTEM);
  assert.equal(light.get('color-primary'), '#003ba7');
  assert.equal(light.get('color-background'), '#f8f9ff');
  assert.equal(light.get('color-on-surface'), '#0b1c30');
  assert.equal(dark.get('color-primary'), '#c9d1ff');
  assert.equal(dark.get('color-background'), '#11131c');
  assert.equal(dark.get('color-on-surface'), '#e1e1ef');
});

for (const [theme, opening] of [
  ['light', LIGHT],
  ['dark', DARK_SYSTEM],
]) {
  test(`contrast pairs meet the minimum in the ${theme} theme`, () => {
    const map = block(opening);
    const failures = [];
    for (const [text, surface, minimum] of PAIRS) {
      const foreground = map.get(`color-${text}`);
      const background = map.get(`color-${surface}`);
      if (!foreground || !background) {
        failures.push(`${text} on ${surface}: role missing`);
        continue;
      }
      const ratio = contrast(foreground, background);
      if (ratio < minimum) failures.push(`${text} on ${surface}: ${ratio.toFixed(2)} < ${minimum}`);
    }
    assert.deepEqual(failures, []);
  });
}

// Elevation (change tenantadmin-stitch-layout): one shadow colour role per theme and shadows built from tokens only.
const SHADOWS = ['card', 'raised', 'primary', 'primary-hover', 'drawer'];

test('every theme defines the shadow colour role', () => {
  for (const opening of [LIGHT, DARK_SYSTEM, DARK_MANUAL]) {
    assert.match(block(opening).get('color-shadow') ?? '', /^#[0-9a-f]{6}$/i, opening);
  }
});

test('the shadow tokens exist and use no colour literal', () => {
  const tokens = new Map([...css.matchAll(/--shadow-([a-z-]+):\s*([^;]+);/g)].map((m) => [m[1], m[2].trim()]));
  for (const name of SHADOWS) {
    const value = tokens.get(name);
    assert.ok(value, `missing --shadow-${name}`);
    assert.doesNotMatch(value, /#[0-9a-f]{3,8}\b|rgba?\(/i, `--shadow-${name} has a colour literal`);
    assert.match(value, /var\(--color-/, `--shadow-${name} must use a colour token`);
  }
});
