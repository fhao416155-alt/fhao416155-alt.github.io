#!/usr/bin/env node
/**
 * sync-web.mjs — copy the slim 小猫大乱斗 publish bundle (index.html + the assets the game really
 * loads, made by `python3 /workspace/maomao_shooter/src/make_pub.py` → /tmp/shoot_pub) into www/.
 * Everything is bundled inside the app: the game runs fully offline, nothing is fetched from the web.
 * Adds one <script src="native-bridge.js"> before </body> (iOS audio unlock + no long-press menus).
 * In CI the repo already contains www/, so a missing source keeps it.
 */
import { readFileSync, writeFileSync, existsSync, statSync, mkdirSync, rmSync, cpSync, readdirSync } from 'node:fs';
import { dirname, resolve, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createHash } from 'node:crypto';

const here = dirname(fileURLToPath(import.meta.url));
const root = resolve(here, '..');
const src = resolve(process.env.SHOOT_PUB || '/tmp/shoot_pub');
const www = resolve(root, 'www');
const TAG = '<script src="native-bridge.js"></script>';
const bridge = resolve(root, 'scripts/native-bridge.js');

if (!existsSync(join(src, 'index.html'))) {
  if (existsSync(join(www, 'index.html'))) { console.log(`[sync-web] ${src} not found — keeping existing www/`); process.exit(0); }
  console.error(`[sync-web] source not found: ${src}`); process.exit(1);
}
rmSync(www, { recursive: true, force: true });
mkdirSync(www, { recursive: true });
cpSync(src, www, { recursive: true });
let html = readFileSync(join(www, 'index.html'), 'utf8');
if (!html.includes(TAG)) {
  const i = html.lastIndexOf('</body>');
  if (i < 0) { console.error('[sync-web] no </body>'); process.exit(1); }
  html = html.slice(0, i) + TAG + '\n' + html.slice(i);
}
writeFileSync(join(www, 'index.html'), html);
cpSync(bridge, join(www, 'native-bridge.js'));
let n = 0, bytes = 0;
const walk = (d) => { for (const f of readdirSync(d, { withFileTypes: true })) { const p = join(d, f.name); if (f.isDirectory()) walk(p); else { n++; bytes += statSync(p).size; } } };
walk(www);
const sha = createHash('sha256').update(readFileSync(join(src, 'index.html'))).digest('hex').slice(0, 12);
console.log(`[sync-web] ${src} (index sha256 ${sha}) -> www/ : ${n} files, ${(bytes / 1048576).toFixed(1)} MB`);
