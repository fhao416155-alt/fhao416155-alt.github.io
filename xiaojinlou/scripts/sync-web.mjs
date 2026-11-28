#!/usr/bin/env node
/**
 * sync-web.mjs — copy the built 宵禁楼 game into www/ and inject the native bridge.
 *
 * Source: $XJ_GAME, default ../../game/index.html (= /workspace/xiaojinlou-ios/game/index.html,
 * produced by /workspace/xiaojinlou-ios/tools/build_game.py from the pristine App Store build).
 * The only change made here is one <script> tag for native-bridge.js right before the final
 * </body>, so every game function already exists when the bridge runs.
 *
 * In CI the repo already contains www/index.html, so a missing source just keeps it.
 */
import { readFileSync, writeFileSync, existsSync, statSync, mkdirSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createHash } from 'node:crypto';

const here = dirname(fileURLToPath(import.meta.url));
const root = resolve(here, '..');
const src = resolve(process.env.XJ_GAME || resolve(root, '../../game/index.html'));
const out = resolve(root, 'www/index.html');
const TAG = '<script src="native-bridge.js"></script>';

if (!existsSync(src)) {
  if (existsSync(out)) { console.log(`[sync-web] source ${src} not found — keeping existing www/index.html`); process.exit(0); }
  console.error(`[sync-web] source not found: ${src}`); process.exit(1);
}
let html = readFileSync(src, 'utf8');
if (/const XJ_DEBUG\s*=\s*true/.test(html)) { console.error('[sync-web] refusing to ship a DEBUG build (XJ_DEBUG=true).'); process.exit(1); }
if (!html.includes(TAG)) {
  const i = html.lastIndexOf('</body>');
  if (i < 0) { console.error('[sync-web] no </body> in source'); process.exit(1); }
  html = html.slice(0, i) + TAG + '\n' + html.slice(i);
}
mkdirSync(dirname(out), { recursive: true });
writeFileSync(out, html);
const sha = createHash('sha256').update(readFileSync(src)).digest('hex').slice(0, 12);
console.log(`[sync-web] ${src} (${statSync(src).size} B, sha256 ${sha}) -> www/index.html (+native-bridge.js)`);
