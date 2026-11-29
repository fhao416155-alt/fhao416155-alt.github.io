#!/usr/bin/env node
/**
 * Capture App Store screenshots from game/index.html (build 12), Japanese UI.
 * 6.9" 1320x2868 and 6.5" 1284x2778. No debug UI, no IAP/CNY prices.
 * Does not modify the game.
 */
import { createRequire } from 'node:module';
import { resolve, dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { mkdirSync, createReadStream, existsSync, writeFileSync } from 'node:fs';
import http from 'node:http';

const require = createRequire(import.meta.url);
const { chromium, devices } = require(process.env.PW || '/tmp/pw/node_modules/playwright');

const here = dirname(fileURLToPath(import.meta.url));
const GAME_DIR = resolve(here, '../game');
const OUT = here;
mkdirSync(join(OUT, 'iphone_69'), { recursive: true });
mkdirSync(join(OUT, 'iphone_65'), { recursive: true });

const SIZES = [
  { key: '69', dir: 'iphone_69', label: '6.9"', vw: 440, vh: 956, dsf: 3, expect: [1320, 2868] },
  { key: '65', dir: 'iphone_65', label: '6.5"', vw: 428, vh: 926, dsf: 3, expect: [1284, 2778] },
];

const srv = http.createServer((q, r) => {
  let p = decodeURIComponent((q.url || '/').split('?')[0]);
  if (p === '/') p = '/index.html';
  const f = join(GAME_DIR, p);
  if (!f.startsWith(GAME_DIR) || !existsSync(f)) { r.writeHead(404); r.end(); return; }
  r.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
  createReadStream(f).pipe(r);
});

function hideCss() {
  return `
    #debugDrawer, #btnToggleDebug, #testSceneBanner, #speedBar, #startBar,
    .debug, .debug-label, body.xj-devmode #debugDrawer { display: none !important; }
  `;
}

async function prepare(page) {
  await page.addStyleTag({ content: hideCss() });
  await page.waitForFunction(() => window.XJ && window.__game && document.querySelector('#btnMenuStart'), { timeout: 120000 });
  await page.waitForFunction(() => !window.__game || __game.artReady === undefined || __game.artReady(), { timeout: 120000 }).catch(() => {});
  await page.evaluate(() => {
    const S = XJ.S();
    S.ladder.maxCleared = 7;
    S.ladder.firstClear = [1, 1, 1, 1, 1, 1, 1];
    S.ladder.stars = [3, 3, 3, 3, 3, 3, 3];
    S.ladder.title = '守夜人';
    S.xiang = 360;
    S.frag.n = 7;
    S.frag.total = 12;
    S.skins.owned = Object.keys(XJ.SKINS);
    S.skins.equipped = 'kitsune_yako';
    if (S.inv) { /* leave default */ }
    XJ.save();
    try { XJ.closePages(); } catch (e) {}
    try { XJ.refreshMenu(); } catch (e) {}
  });
  await page.waitForTimeout(800);
}

async function shot(page, dir, name) {
  const path = join(OUT, dir, name + '.png');
  await page.screenshot({ path, fullPage: false, type: 'png', animations: 'disabled' });
  console.log('  saved', path);
  return path;
}

async function setupRun(page) {
  await page.evaluate(() => {
    try { XJ.closePages(); } catch (e) {}
    try { XJ.setNight(7); } catch (e) {}
    const start = (window.__game && __game.startGame) ? __game.startGame : window.startGame;
    start();
  });
  await page.waitForFunction(() => window.__game && __game.getState && __game.getState() && __game.getState().phase !== 'menu' && XJ.run(), { timeout: 30000 });
  const claimed = await page.evaluate(() => {
    const st = __game.getState();
    let empty = -1;
    const rooms = __game.ROOMS || [];
    for (let i = 0; i < rooms.length; i++) {
      if (!st.occupants || !st.occupants[i]) { empty = i; break; }
    }
    const ok = empty >= 0 && __game.claimRoom(empty);
    const st1 = __game.getState();
    const id = st1.playerRoom;
    const o = st1.occupants[id];
    if (o) {
      o.gold = 800;
      o.doorLv = 3;
      o.doorHp = (__game.T && __game.T.DOOR_HP && __game.T.DOOR_HP[3]) || 140;
      o.bedLv = 2;
    }
    st1.spirit = 80;
    try { __game.placeBuilding(id, 'TOWER', true); } catch (e) {}
    try { __game.placeBuilding(id, 'SEAL', true); } catch (e) {}
    try { __game.placeBuilding(id, 'RING', true); } catch (e) {}
    const o2 = __game.getState().occupants[id];
    if (o2 && o2.buildings) {
      for (const b of o2.buildings) {
        if (b.type === 'TOWER' || b.type === 'SEAL' || b.type === 'RING') b.lv = Math.max(b.lv || 1, 2);
      }
    }
    try { __game.selectDoor(); } catch (e) { __game.getState().selected = { kind: 'door', roomId: id }; }
    try { if (typeof syncButtons === 'function') syncButtons(); } catch (e) {}
    try { __game.camCenterOnRoom(id); } catch (e) {}
    try { __game.setCam({ zoom: 1.15, follow: false }); } catch (e) {}
    try { __game.fitCanvas(); } catch (e) {}
    return { ok, empty, id, blds: (o2 && o2.buildings) ? o2.buildings.map(b => b.type + 'L' + b.lv) : [] };
  });
  console.log('    run setup', JSON.stringify(claimed));
  await page.waitForTimeout(700);
  return claimed;
}

async function poseBoss(page) {
  const info = await page.evaluate(() => {
    const st = __game.getState();
    const T = __game.T;
    st.time = Math.max(st.time, T.PREP_TIME);
    try { if (typeof spawnMainIfNeeded === 'function') spawnMainIfNeeded(); } catch (e) {}
    let m = (st.monsters || []).find(x => x.kind === 'main');
    if (!m && st.monsters && st.monsters[0]) m = st.monsters[0];
    const id = st.playerRoom;
    const rm = __game.ROOMS[id];
    if (m && rm) {
      m.targetRoom = id;
      m.mode = 'seek';
      m.path = [];
      m.alive = true;
      m.x = rm.door.x + rm.door.w / 2;
      m.y = rm.door.y + rm.door.h / 2 + 28;
      m.smashLeft = 3;
      m.attackTimer = 0.12;
      const o = st.occupants[id];
      if (o) o.doorHp = Math.max(40, (o.doorHp || 140) * 0.55);
    }
    try { __game.camCenterOn(m.x, m.y - 20); } catch (e) {
      try { __game.camCenterOnRoom(id); } catch (e2) {}
    }
    try { __game.setCam({ zoom: 1.35, follow: false }); } catch (e) {}
    try { if (typeof syncButtons === 'function') syncButtons(); } catch (e) {}
    return m ? { typeId: m.typeId, name: m.name, x: m.x, y: m.y, hp: m.hp } : { missing: true };
  });
  console.log('    boss pose', JSON.stringify(info));
  await page.waitForTimeout(450);
  try { await page.evaluate(() => { if (__game.pauseGame) __game.pauseGame(); }); } catch (e) {}
  await page.waitForTimeout(200);
  return info;
}

async function captureSize(browser, size) {
  const iphone = devices['iPhone 14 Pro Max'];
  const ctx = await browser.newContext({
    ...iphone,
    viewport: { width: size.vw, height: size.vh },
    deviceScaleFactor: size.dsf,
    locale: 'ja-JP',
    isMobile: true,
    hasTouch: true,
  });
  await ctx.addInitScript(() => {
    localStorage.setItem('xj_player_name_seen_v1', '1');
    localStorage.setItem('xj_player_name_v1', '夜守り');
    localStorage.setItem('xj_lang_v1', 'ja');
    localStorage.setItem('xiaojinlou_tutorial_done', '1');
  });
  const page = await ctx.newPage();
  const errs = [];
  page.on('pageerror', e => errs.push(String(e)));
  await page.goto(`http://127.0.0.1:${srv.address().port}/`, { waitUntil: 'load', timeout: 180000 });
  await page.waitForSelector('#btnMenuStart', { timeout: 120000 });
  await page.waitForTimeout(1500);
  await prepare(page);

  // 01 title
  await page.evaluate(() => { try { XJ.closePages(); } catch (e) {} });
  await page.waitForTimeout(900);
  await shot(page, size.dir, '01_title');

  // 05 shop (香火 only, no IAP)
  await page.evaluate(() => { XJ.openPage('shop', 'start'); });
  await page.waitForTimeout(800);
  await shot(page, size.dir, '05_shop');

  // 06 wardrobe with skins
  await page.evaluate(() => { XJ.openPage('wardrobe', 'kitsune_yako'); });
  await page.waitForTimeout(1200);
  await shot(page, size.dir, '06_wardrobe');

  // 04 bosses / nights
  await page.evaluate(() => { XJ.openPage('nights'); });
  await page.waitForTimeout(1000);
  await shot(page, size.dir, '04_bosses');

  // close and start a run
  await page.evaluate(() => { try { XJ.closePages(); } catch (e) {} });
  await page.waitForTimeout(300);
  await setupRun(page);
  await shot(page, size.dir, '03_buildings');

  await poseBoss(page);
  await shot(page, size.dir, '02_gameplay_boss');

  if (errs.length) console.log('  page errors', errs.slice(0, 5));
  await ctx.close();
}

await new Promise(res => srv.listen(0, '127.0.0.1', res));
console.log('serving', GAME_DIR, 'on', srv.address().port);
const browser = await chromium.launch({ headless: true, executablePath: process.env.CHROME || '/opt/ungoogled-chromium/chrome' });
try {
  for (const size of SIZES) {
    console.log('\n===', size.label, size.expect.join('x'), '===');
    await captureSize(browser, size);
  }
} finally {
  await browser.close();
  srv.close();
}
console.log('\ndone');
