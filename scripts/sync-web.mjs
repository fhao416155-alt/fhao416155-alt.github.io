#!/usr/bin/env node
/**
 * sync-web.mjs — copy the finished game (../v3/index.html, READ-ONLY source) into www/
 * and inject the native bridge. Re-run any time v3 is rebuilt:
 *
 *   npm run sync:web        # copy + inject only
 *   npm run sync:ios        # copy + inject + `npx cap sync ios`
 *
 * The game file itself is never edited by hand: the only change is one <script> tag
 * for native-bridge.js placed right before the final </body>, so every game function
 * already exists when the bridge runs. iOS-only gameplay patches (kitten in 敲敲小老鼠,
 * help text, interstitial frequency) live in www/native-bridge.js and www/art/; this
 * script recopies v3 and must not strip those files.
 *
 * In CI (GitHub Actions) the repo contains www/index.html already, so this script is
 * optional there; set WABAO_V3=/path/to/index.html to point at another source.
 */
import { readFileSync, writeFileSync, existsSync, statSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createHash } from 'node:crypto';

const here = dirname(fileURLToPath(import.meta.url));
const root = resolve(here, '..');
const src = resolve(process.env.WABAO_V3 || resolve(root, '../v3/index.html'));
const out = resolve(root, 'www/index.html');
const TAG = '<script src="native-bridge.js"></script>';

if (!existsSync(src)) {
  if (existsSync(out)) {
    console.log(`[sync-web] source ${src} not found — keeping existing www/index.html`);
    process.exit(0);
  }
  console.error(`[sync-web] source not found: ${src}`);
  process.exit(1);
}

let html = readFileSync(src, 'utf8');
if (html.includes('window.__G=') && /var DEBUG=true;/.test(html)) {
  console.error('[sync-web] refusing to ship a DEBUG build (index_debug.html). Use v3/index.html.');
  process.exit(1);
}
if (!html.includes(TAG)) {
  const i = html.lastIndexOf('</body>');
  if (i < 0) { console.error('[sync-web] no </body> in source'); process.exit(1); }
  html = html.slice(0, i) + TAG + '\n' + html.slice(i);
}
writeFileSync(out, html);
const sha = createHash('sha256').update(readFileSync(src)).digest('hex').slice(0, 12);
console.log(`[sync-web] ${src} (${statSync(src).size} B, sha256 ${sha}) -> www/index.html (+native-bridge.js)`);
