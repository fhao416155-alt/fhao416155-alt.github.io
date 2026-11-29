#!/usr/bin/env node
/** Re-capture only 02 gameplay and 03 buildings with a filled camera and no pause/debug overlays. */
import { createRequire } from 'node:module';
import { resolve, dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createReadStream, existsSync } from 'node:fs';
import http from 'node:http';

const require = createRequire(import.meta.url);
const { chromium, devices } = require(process.env.PW || '/tmp/pw/node_modules/playwright');
const here = dirname(fileURLToPath(import.meta.url));
const GAME_DIR = resolve(here, '../game');
const OUT = here;

const SIZES = [
  { dir: 'iphone_69', vw: 440, vh: 956, dsf: 3 },
  { dir: 'iphone_65', vw: 428, vh: 926, dsf: 3 },
];

const srv = http.createServer((q, r) => {
  let p = decodeURIComponent((q.url || '/').split('?')[0]);
  if (p === '/') p = '/index.html';
  const f = join(GAME_DIR, p);
  if (!f.startsWith(GAME_DIR) || !existsSync(f)) { r.writeHead(404); r.end(); return; }
  r.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
  createReadStream(f).pipe(r);
});

const HIDE = `
  #debugDrawer, #btnToggleDebug, #testSceneBanner, #speedBar, #startBar,
  .debug, .debug-label, #overlay { display: none !important; }
  #msg, #msg.xj-show { display: none !important; }
`;
const SHEET = `
  #debugDrawer, #btnToggleDebug, #testSceneBanner, #speedBar, #startBar,
  .debug, .debug-label, #overlay, #msg, #msg.xj-show { display: none !important; }
  body.xj-play.xj-sheet-open #panel{
    position: fixed !important;
    left: 10px !important; right: 10px !important;
    top: auto !important; bottom: 12px !important;
    width: auto !important; max-width: none !important;
    max-height: 40vh !important; height: auto !important;
    visibility: visible !important; opacity: 1 !important;
    transform: none !important;
  }
`;

async function shot(page, dir, name) {
  const path = join(OUT, dir, name + '.png');
  await page.screenshot({ path, fullPage: false, type: 'png', animations: 'disabled' });
  console.log('  saved', path);
}

await new Promise(res => srv.listen(0, '127.0.0.1', res));
const browser = await chromium.launch({ headless: true, executablePath: process.env.CHROME || '/opt/ungoogled-chromium/chrome' });

for (const size of SIZES) {
  console.log('\n===', size.dir, '===');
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
  await page.goto(`http://127.0.0.1:${srv.address().port}/`, { waitUntil: 'load', timeout: 180000 });
  await page.waitForSelector('#btnMenuStart', { timeout: 120000 });
  await page.waitForTimeout(1200);
  await page.addStyleTag({ content: HIDE });
  await page.evaluate(() => {
    const S = XJ.S();
    S.ladder.maxCleared = 7;
    S.ladder.firstClear = [1,1,1,1,1,1,1];
    S.ladder.stars = [3,3,3,3,3,3,3];
    S.xiang = 360;
    S.skins.owned = Object.keys(XJ.SKINS);
    S.skins.equipped = 'kitsune_yako';
    XJ.save();
    try { XJ.closePages(); } catch (e) {}
    try { XJ.refreshMenu(); } catch (e) {}
  });

  await page.evaluate(() => {
    try { XJ.setNight(7); } catch (e) {}
    const start = (window.__game && __game.startGame) ? __game.startGame : window.startGame;
    start();
  });
  await page.waitForFunction(() => window.__game && __game.getState && __game.getState() && __game.getState().phase !== 'menu' && XJ.run(), { timeout: 30000 });

  const setup = await page.evaluate(() => {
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
      o.gold = 96;
      o.doorLv = 3;
      o.doorHp = (__game.T && __game.T.DOOR_HP && __game.T.DOOR_HP[3]) || 140;
      o.bedLv = 2;
    }
    st1.spirit = 18;
    st1.selected = null;
    if (st1._xjTile != null) st1._xjTile = null;
    try { __game.placeBuilding(id, 'TOWER', true); } catch (e) {}
    try { __game.placeBuilding(id, 'SEAL', true); } catch (e) {}
    try { __game.placeBuilding(id, 'RING', true); } catch (e) {}
    const o2 = __game.getState().occupants[id];
    if (o2 && o2.buildings) {
      for (const b of o2.buildings) {
        if (b.type === 'TOWER' || b.type === 'SEAL' || b.type === 'RING') b.lv = Math.max(b.lv || 1, 2);
      }
    }
    // pick an empty tile so the build sheet opens
    const tiles = (__game.ROOMS[id] && __game.ROOMS[id].tiles) || [];
    let ti = -1;
    for (let i = 0; i < tiles.length; i++) {
      if (tiles[i] && !tiles[i].occ) { ti = i; break; }
    }
    if (ti >= 0) st1._xjTile = ti;
    st1.selected = null;
    try { if (typeof syncButtons === 'function') syncButtons(); } catch (e) {}
    try { if (typeof syncSheet === 'function') syncSheet(); } catch (e) {}
    try { if (__game.fitCanvas) __game.fitCanvas(); } catch (e) {}
    try { __game.camCenterOnRoom(id); } catch (e) {}
    try { __game.setCam({ zoom: 3, follow: false }); } catch (e) {}
    try { if (typeof syncButtons === 'function') syncButtons(); } catch (e) {}
    try { if (typeof syncSheet === 'function') syncSheet(); } catch (e) {}
    const cam = __game.getCam();
    return { ok, id, ti, blds: (o2 && o2.buildings) ? o2.buildings.map(b => b.type + 'L' + b.lv) : [], zoom: cam.zoom, scale: cam.scale };
  });
  console.log('  setup', JSON.stringify(setup));
  await page.addStyleTag({ content: SHEET });
  await page.waitForTimeout(800);
  await shot(page, size.dir, '03_buildings');

  const boss = await page.evaluate(() => {
    const st = __game.getState();
    const T = __game.T;
    st.time = Math.max(st.time, T.PREP_TIME);
    try { if (typeof spawnMainIfNeeded === 'function') spawnMainIfNeeded(); } catch (e) {}
    let m = (st.monsters || []).find(x => x.kind === 'main') || (st.monsters && st.monsters[0]);
    const id = st.playerRoom;
    const rm = __game.ROOMS[id];
    if (m && rm) {
      m.targetRoom = id;
      m.mode = 'seek';
      m.path = [];
      m.alive = true;
      m.x = rm.door.x + rm.door.w / 2;
      m.y = rm.door.y + rm.door.h / 2 + 30;
      m.smashLeft = 3;
      m.attackTimer = 0.10;
      const o = st.occupants[id];
      if (o) o.doorHp = Math.max(50, ((T.DOOR_HP && T.DOOR_HP[o.doorLv]) || 140) * 0.55);
    }
    st.selected = null;
    st._xjTile = null;
    try { if (typeof clearTile === 'function') clearTile(); } catch (e) {}
    try { if (typeof syncButtons === 'function') syncButtons(); } catch (e) {}
    try { if (typeof syncSheet === 'function') syncSheet(); } catch (e) {}
    const ov = document.getElementById('overlay');
    if (ov) ov.classList.remove('show');
    const doorX = rm.door.x + rm.door.w / 2;
    const doorY = rm.door.y + rm.door.h / 2;
    try { __game.camCenterOn(doorX, doorY + 10); } catch (e) { try { __game.camCenterOnRoom(id); } catch (e2) {} }
    try { __game.setCam({ zoom: 3.5, follow: false }); } catch (e) {}
    try { if (typeof fitCanvas==='function') fitCanvas(); } catch (e) {}
    const cam = __game.getCam();
    return m ? { typeId: m.typeId, name: m.name, x: m.x, y: m.y, zoom: cam.zoom, scale: cam.scale } : { missing: true };
  });
  console.log('  boss', JSON.stringify(boss));
  await page.waitForTimeout(420);
  await shot(page, size.dir, '02_gameplay_boss');
  await ctx.close();
}

await browser.close();
srv.close();
console.log('done');
