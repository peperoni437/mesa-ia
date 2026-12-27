// Node.js 18+, no dependencies. Run node Scripts/browser/check.mjs from the checkout.
// After editing an inline block, run the same command with --hashes. Copy only the
// changed hashes into the CSP, review the diff, then run the check again.
// The checker never rewrites the page. Only run it on a checkout you trust.
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

const args = process.argv.slice(2);
assert(args.length === 0 || (args.length === 1 && args[0] === '--hashes'),
  'Usage: node Scripts/browser/check.mjs [--hashes]');

// HTML normalizes line endings. Every other character between the tags, including
// leading and trailing whitespace, participates in the browser's CSP hash.
const read = path => readFileSync(new URL(path, import.meta.url), 'utf8');
const html = read('../../docs/index.html').replace(/\r\n?/g, '\n');
const scripts = [...html.matchAll(/<script\b([^>]*)>([\s\S]*?)<\/script\s*>/gi)];
const styles = [...html.matchAll(/<style\b[^>]*>([\s\S]*?)<\/style\s*>/gi)];
assert.equal(scripts.length, 2, 'Expected exactly two inline scripts.');
assert.equal(styles.length, 1, 'Expected exactly one inline stylesheet.');
assert.match(scripts[0][1], /^\s*id\s*=\s*(["'])layout-engine\1\s*$/, 'Expected layout-engine first.');
assert.match(scripts[1][1], /^\s*id\s*=\s*(["'])layout-app\1\s*$/, 'Expected layout-app second.');

const engine = scripts[0][2];
const app = scripts[1][2];
const hash = body => "'sha256-" + createHash('sha256').update(body, 'utf8').digest('base64') + "'";
const expected = new Map([
  ['script-src', [hash(engine), hash(app)]],
  ['style-src', [hash(styles[0][1])]],
]);

if (args[0] === '--hashes') {
  for (const [directive, hashes] of expected) console.log(directive + ' ' + hashes.join(' ') + ';');
  process.exit(0);
}

// This narrow parser targets the single-file demo's known markup. Check hashes
// per directive, including any element-specific override. Leave other rules alone.
const policies = [...html.matchAll(/<meta\b[^>]*>/gi)].filter(
  tag => /\bhttp-equiv\s*=\s*["']Content-Security-Policy["']/i.test(tag[0]),
);
assert.equal(policies.length, 1, 'Expected exactly one CSP meta element.');
assert(policies[0].index < Math.min(styles[0].index, scripts[0].index),
  'The CSP must precede all inline scripts and styles.');
const content = policies[0][0].match(/\bcontent\s*=\s*"([^"]*)"/i)?.[1];
assert(content, 'Expected a double-quoted CSP content attribute.');
const directives = new Map();
for (const part of content.split(';').map(value => value.trim()).filter(Boolean)) {
  const [name, ...values] = part.split(/\s+/);
  const key = name.toLowerCase();
  assert(!directives.has(key), 'Duplicate CSP directive ' + key);
  directives.set(key, values);
}
for (const [name, hashes] of expected) {
  for (const key of [name, name + '-elem']) {
    if (key !== name && !directives.has(key)) continue;
    const actual = (directives.get(key) ?? []).filter(token => /^'sha(256|384|512)-/i.test(token));
    assert.deepEqual(actual.sort(), [...hashes].sort(), 'Check ' + key + ' with --hashes.');
  }
}
console.log('CSP hashes match both scripts and the stylesheet.');

// Check the UI script's syntax without starting it. Evaluate the standalone
// engine in its own realm so it has no dependency on the DOM or Node APIs.
new vm.Script(app, { filename: 'layout-app.js' });
const context = vm.createContext(Object.create(null), { codeGeneration: { strings: false, wasm: false } });
vm.runInContext(engine, context, { timeout: 2000, filename: 'layout-engine.js' });
assert.equal(vm.runInContext('typeof plan', context), 'function', 'Missing plan(layout).');

// Expected frames and rejections come from the Swift 1.0.1 Layout.frames() API.
const cases = JSON.parse(read('./swift-vectors.json'));
assert(cases.length > 0 && new Set(cases.map(item => item.id)).size === cases.length,
  'Reference cases must have distinct IDs.');
for (const { id, layout, frames, throws } of cases) {
  const input = JSON.stringify(JSON.stringify(layout));
  const check = `(() => {
    const input = JSON.parse(${input});
    let result;
    try { result = { frames: plan(input) }; }
    catch { result = { throws: true }; }
    return JSON.stringify({ input, ...result });
  })()`;
  const actual = JSON.parse(vm.runInContext(check, context, { timeout: 1000, filename: id }));
  assert.deepEqual(actual, throws ? { input: layout, throws: true } : { input: layout, frames }, id);
}
console.log(`${cases.length} Swift reference cases passed.`);
