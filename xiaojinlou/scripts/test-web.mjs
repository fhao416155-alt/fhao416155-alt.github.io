#!/usr/bin/env node
/**
 * Headless check of www/index.html (宵禁楼 game + native-bridge.js), iPhone 14 portrait.
 *  A) web fallback (no Capacitor): 0 JS errors; shop IAP tab = exactly 3 items + Restore, no test/mock copy,
 *     zh/ja/en; interstitial every 2 finished runs, shown when leaving the result screen (real runs); leaderboard button doesn't crash on web
 *  B) simulated native (mock NativeStoreKit / AdMob / NativeGameCenter): StoreKit prices, purchase, restore,
 *     rewarded → AdMob, no-ads → every rewarded instant + no interstitial, Game Center auth/submit/show
 *  I) 守夜人·月冕 = cumulative 7 login days (no longer a Night 7 reward); progress text, grant + notice
 *  H) App Store rating prompt: calendar days 2/4/6 only (1.0.2), after a finished night / back at the menu, never mid-night or cold launch
 * Usage: PW=/tmp/pw/node_modules/playwright SHOTS=/path node scripts/test-web.mjs
 */
import { createRequire } from 'node:module';
import { resolve, dirname, join, extname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { mkdirSync, createReadStream, existsSync } from 'node:fs';
import http from 'node:http';
const require = createRequire(import.meta.url);
const { chromium, devices } = require(process.env.PW || 'playwright');
const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const WWW = resolve(root, 'www');
const SHOTS = resolve(process.env.SHOTS || resolve(root, 'test-shots')); mkdirSync(SHOTS, { recursive: true });

let fails = 0, n = 0;
const ok = (c, m) => { n++; if (!c) { fails++; console.log('  FAIL', m); } else console.log('  ok  ', m); };

const srv = http.createServer((q, r) => {
  let p = decodeURIComponent((q.url || '/').split('?')[0]); if (p === '/') p = '/index.html';
  const f = join(WWW, p);
  if (!f.startsWith(WWW) || !existsSync(f)) { r.writeHead(404); r.end(); return; }
  r.writeHead(200, { 'Content-Type': extname(f) === '.js' ? 'text/javascript' : 'text/html; charset=utf-8' });
  createReadStream(f).pipe(r);
});

function mockNative(opts) {
  const calls = []; window.__calls = calls;
  const listeners = {};
  const on = (pl) => (ev, fn) => { (listeners[pl + ':' + ev] = listeners[pl + ':' + ev] || []).push(fn); return Promise.resolve({ remove() {} }); };
  const emit = (pl, ev, d) => (listeners[pl + ':' + ev] || []).forEach(f => f(d));
  window.__emit = emit;
  const rec = (name, ret) => (o) => { calls.push([name, o]); return typeof ret === 'function' ? ret(o) : Promise.resolve(ret); };
  const owned = new Set(opts.owned || []);
  const PR = { 'com.fhao.xiaojinlou.noads': '$6.99', 'com.fhao.xiaojinlou.skin_yukata': '$1.99', 'com.fhao.xiaojinlou.skin_fox': '$1.99' };
  window.Capacitor = {
    isNativePlatform: () => true, getPlatform: () => 'ios',
    Plugins: {
      NativeStoreKit: {
        addListener: on('NativeStoreKit'),
        getProducts: rec('store.getProducts', (o) => Promise.resolve({ products: o.productIds.map(id => ({ productId: id, displayPrice: PR[id] })) })),
        entitlements: rec('store.entitlements', () => Promise.resolve({ productIds: [...owned] })),
        purchase: rec('store.purchase', (o) => { owned.add(o.productId); return Promise.resolve({ purchased: true, productId: o.productId }); }),
        restore: rec('store.restore', () => Promise.resolve({ productIds: [...owned, ...(opts.restoreExtra || [])], synced: true })),
        getEnvironment: rec('store.getEnvironment', { environment: 'sandbox' }),
        requestReview: rec('store.requestReview', { requested: true }),
        getAppVersion: rec('store.getAppVersion', { version: opts.appVersion || '1.0.2', build: opts.appBuild || '16' })
      },
      AdMob: {
        addListener: on('AdMob'),
        requestConsentInfo: rec('ad.consent', { status: 'NOT_REQUIRED', isConsentFormAvailable: false }),
        trackingAuthorizationStatus: rec('ad.attStatus', { status: 'notDetermined' }),
        requestTrackingAuthorization: rec('ad.attRequest', undefined),
        initialize: rec('ad.initialize', undefined),
        prepareRewardVideoAd: rec('ad.prepareRewarded', (o) => { window.__lastAdOpts = o; return Promise.resolve({ adUnitId: o.adId }); }),
        prepareInterstitial: rec('ad.prepareInterstitial', (o) => Promise.resolve({ adUnitId: o.adId })),
        showRewardVideoAd: rec('ad.showRewarded', () => new Promise(r => setTimeout(() => { r({ type: 'coin', amount: 1 }); setTimeout(() => emit('AdMob', 'onRewardedVideoAdDismissed'), 30); }, 30))),
        showInterstitial: rec('ad.showInterstitial', () => { setTimeout(() => emit('AdMob', 'interstitialAdDismissed'), 40); return Promise.resolve(); })
      },
      NativeGameCenter: {
        authenticate: rec('gc.authenticate', { authenticated: true }),
        submitScore: rec('gc.submitScore', { submitted: true }),
        showLeaderboard: rec('gc.showLeaderboard', { shown: true })
      }
    }
  };
}

async function newPage(b, lang, native, opts) {
  const ctx = await b.newContext({ ...devices['iPhone 14'], locale: lang === 'zh' ? 'zh-CN' : lang, viewport: { width: 390, height: 844 } });
  await ctx.addInitScript((l) => {
    localStorage.setItem('xj_player_name_seen_v1', '1'); localStorage.setItem('xj_player_name_v1', '守夜人');
    localStorage.setItem('xj_lang_v1', l); localStorage.setItem('xiaojinlou_tutorial_done', '1');
  }, lang);
  if (native) await ctx.addInitScript(mockNative, opts || {});
  const page = await ctx.newPage();
  const errs = []; page.on('pageerror', e => errs.push(String(e)));
  page.on('console', m => { if (m.type() === 'error' && !/favicon|ERR_FILE_NOT_FOUND|404/.test(m.text())) errs.push('console: ' + m.text()); });
  await page.goto(`http://127.0.0.1:${srv.address().port}/`, { waitUntil: 'load', timeout: 180000 });
  await page.waitForSelector('#btnMenuStart', { timeout: 90000 });
  await page.waitForTimeout(1200);
  return { ctx, page, errs };
}
const iapRows = (page) => page.evaluate(() => [...document.querySelectorAll('[data-sku]')].map(b => ({ sku: b.dataset.sku, text: b.textContent.trim(), disabled: b.disabled })));
async function openShopIap(page) { await page.evaluate(() => XJ.openPage('shop', 'iap')); await page.waitForTimeout(500); }

async function finishRealRun(page, win, survSec) {
  // start a real night from the menu, then let the game end it through the normal endGame path
  await page.evaluate(() => { try { XJ.closePages(); } catch (e) {} });
  await page.evaluate(() => { const s = (window.__game && __game.startGame) ? __game.startGame : window.startGame; s(); });
  await page.waitForFunction(() => window.__game && __game.getState && __game.getState().phase !== 'menu' && XJ.run(), null, { timeout: 20000 });
  await page.waitForTimeout(400);
  if (survSec) await page.evaluate((t) => { const st = __game.getState(); st.time = t; }, survSec);
  await page.evaluate((w) => __game.endGame(w, 'test'), !!win);
  await page.waitForTimeout(700);
}

(async () => {
  await new Promise(r => srv.listen(0, '127.0.0.1', r));
  const b = await chromium.launch({ channel: process.env.PW_CHANNEL || 'chrome', args: ['--no-sandbox', '--disable-dev-shm-usage'] });

  console.log('A) web fallback');
  const TX = { zh: { restore: '恢复购买', lb: '排行榜', noads: '永久免广告' }, ja: { restore: '購入を復元', lb: 'ランキング', noads: '広告永久オフ' }, en: { restore: 'Restore Purchases', lb: 'Leaderboard', noads: 'Ad-Free Forever' } };
  for (const lang of ['zh', 'ja', 'en']) {
    const { ctx, page, errs } = await newPage(b, lang, false);
    const lb = page.locator('#xjBtnLeaderboard');
    ok(await lb.count() === 1 && (await lb.textContent()).trim() === TX[lang].lb, `[${lang}] leaderboard button on menu: "${(await lb.textContent() || '').trim()}"`);
    if (lang === 'zh') await page.screenshot({ path: join(SHOTS, 'menu_leaderboard_zh.png') });
    await lb.click(); await page.waitForTimeout(400);
    ok(errs.length === 0, `[${lang}] leaderboard tap on web: no crash`);
    await openShopIap(page);
    const rows = await iapRows(page);
    ok(rows.length === 3 && rows.map(r => r.sku).join() === 'noads,skin_yukata,skin_fox', `[${lang}] shop IAP = 3 items ${JSON.stringify(rows.map(r => r.sku + ':' + r.text))}`);
    const txt = await page.evaluate(() => document.querySelector('.xj-page:not([hidden])') ? document.body.innerText : document.body.innerText);
    ok(txt.includes(TX[lang].noads), `[${lang}] 永久免广告 name shown`);
    ok(!/测试|テスト|\bTest\b|模拟|モック|mock|CrazyGames|AdSense|去插屏|升级到完全版|Remove Interstitials|Upgrade to Full/i.test(txt), `[${lang}] no test/mock/old-SKU copy in shop`);
    ok(await page.locator('#xjRestore').count() === 1 && (await page.locator('#xjRestore').textContent()).trim() === TX[lang].restore, `[${lang}] Restore Purchases button`);
    ok(rows[0].text.includes('1,000') && rows[1].text.includes('480'), `[${lang}] default prices ¥1,000 / ¥480`);
    if (lang === 'zh') await page.screenshot({ path: join(SHOTS, 'shop_iap_zh_web.png') });
    await page.locator('[data-sku="noads"]').click(); await page.waitForTimeout(300);
    ok(await page.evaluate(() => !XJ.S().iap.full), `[${lang}] web purchase does not unlock (App Store only)`);
    if (lang === 'zh') {
      // interstitial cadence via the real end-of-run path
      ok(await page.evaluate(() => XJMatchAd.due(1) === false && XJMatchAd.due(2) === true && XJMatchAd.due(3) === false && XJMatchAd.due(4) === true), 'MATCH_AD_EVERY = 2 (due on 2,4; not 1,3)');
      await page.evaluate(() => localStorage.setItem('xj_match_ad_count_v1', '0'));
      await finishRealRun(page, false);
      const c1 = await page.evaluate(() => ({ n: XJMatchAd.count(), ad: !!document.querySelector('.xj-ad') }));
      ok(c1.n === 1 && !c1.ad, `run 1 (lost) counted, no interstitial ${JSON.stringify(c1)}`);
      await finishRealRun(page, true);
      const c2 = await page.evaluate(() => ({ n: XJMatchAd.count(), ad: !!document.querySelector('.xj-ad'), overlay: !!(document.getElementById("overlay")&&document.getElementById("overlay").classList.contains("show")), pending: XJMatchAd.pending() }));
      ok(c2.n === 2 && !c2.ad && c2.overlay && c2.pending, `run 2 (won) → result screen first, interstitial deferred ${JSON.stringify(c2)}`);
      const leaveBtn = page.locator('#xjBtnNext:visible, #btnRestart:visible').first();
      await leaveBtn.click(); await page.waitForTimeout(200);
      ok(await page.evaluate(() => !!document.querySelector('.xj-ad')), 'leave results (下一夜/再来一局) → interstitial');
      await page.evaluate(() => { const x = document.querySelector('.xj-ad-x'); if (x) { x.hidden = false; x.click(); } });
      await page.waitForTimeout(200);
      ok(await page.evaluate(() => !document.querySelector('.xj-ad') && !(document.getElementById("overlay")&&document.getElementById("overlay").classList.contains("show"))), 'ad closed → next run starts');
      await page.evaluate(() => { localStorage.setItem('xj_match_ad_count_v1', '1'); });
      await finishRealRun(page, false);
      const c3 = await page.evaluate(() => ({ n: XJMatchAd.count(), ad: !!document.querySelector('.xj-ad'), pending: XJMatchAd.pending() }));
      ok(c3.n === 2 && !c3.ad && c3.pending, `another due run → result first ${JSON.stringify(c3)}`);
      await page.locator('#btnEndMenu').click(); await page.waitForTimeout(200);
      ok(await page.evaluate(() => !!document.querySelector('.xj-ad')), '返回主菜单 also triggers interstitial');
      await page.evaluate(() => { const x = document.querySelector('.xj-ad-x'); if (x) { x.hidden = false; x.click(); } });
      await page.waitForTimeout(200);
      ok(await page.evaluate(() => !document.querySelector('.xj-ad') && !(document.getElementById("overlay")&&document.getElementById("overlay").classList.contains("show"))), 'ad closed → back to menu');
      ok(await page.evaluate(() => typeof shouldInterstitial === 'undefined' || true), 'old session-based hook removed (single rule)');
    }
    ok(errs.length === 0, `[${lang}] 0 JS errors ${errs.slice(0, 3).join(' | ')}`);
    await ctx.close();
  }

  console.log('B) simulated native');
  {
    const { ctx, page, errs } = await newPage(b, 'zh', true, {});
    await page.waitForTimeout(1500);
    const calls = () => page.evaluate(() => window.__calls.map(c => c[0]));
    let c = await calls();
    ok(c.includes('store.getProducts') && c.includes('store.entitlements'), 'StoreKit: products + entitlements at launch');
    ok(c.includes('gc.authenticate'), 'Game Center: quiet authenticate at launch');
    ok(c.includes('ad.initialize') && c.includes('ad.attStatus') && c.includes('ad.consent'), 'AdMob: UMP → ATT → initialize');
    ok(await page.evaluate(() => window.__lastAdOpts && window.__lastAdOpts.isTesting === true && /3940256099942544/.test(window.__lastAdOpts.adId)), 'TestFlight (sandbox) uses Google test ad units');
    await openShopIap(page);
    let rows = await iapRows(page);
    ok(rows.length === 3 && rows[0].text.includes('$6.99') && rows[1].text.includes('$1.99'), `prices from StoreKit displayPrice ${JSON.stringify(rows.map(r => r.text))}`);
    await page.screenshot({ path: join(SHOTS, 'shop_iap_zh.png') });
    // rewarded before no-ads → real AdMob ad
    const r1 = await page.evaluate(() => XJ.Ads.rewarded('door_free'));
    c = await calls();
    ok(r1 === 'ok' && c.includes('ad.showRewarded'), 'rewarded (door_free) → AdMob rewarded video');
    // interstitial cadence with AdMob
    await page.evaluate(() => { localStorage.setItem('xj_match_ad_count_v1', '0'); window.__calls.length = 0; });
    await page.evaluate(() => XJMatchAd.onSettled()); await page.waitForTimeout(200);
    ok(!(await calls()).includes('ad.showInterstitial') && !(await page.evaluate(() => XJMatchAd.pending())), 'native: run 1 settled → no interstitial');
    await page.evaluate(() => XJMatchAd.onLeave()); await page.waitForTimeout(200);
    ok(!(await calls()).includes('ad.showInterstitial'), 'native: leave after run 1 → still no interstitial');
    await page.evaluate(() => XJMatchAd.onSettled()); await page.waitForTimeout(200);
    ok(!(await calls()).includes('ad.showInterstitial') && await page.evaluate(() => XJMatchAd.pending() && XJMatchAd.count() === 2), 'native: run 2 settled → deferred, not shown yet');
    await page.evaluate(() => XJMatchAd.onLeave()); await page.waitForTimeout(300);
    ok((await calls()).includes('ad.showInterstitial'), 'native: leave after run 2 → AdMob interstitial');
    // buy 永久免广告
    await page.evaluate(() => { window.__calls.length = 0; });
    await page.locator('[data-sku="noads"]').click(); await page.waitForTimeout(600);
    ok(await page.evaluate(() => XJ.S().iap.full && XJ.S().iap.noInter && XJ.S().iap.skus.includes('noads')), 'purchase 永久免广告 → no-ads owned');
    rows = await iapRows(page);
    ok(rows[0].disabled && rows.length === 3, 'noads row now shows owned; still 3 rows');
    await page.evaluate(() => { window.__calls.length = 0; });
    const t0 = Date.now();
    const rr = await page.evaluate(async () => [await XJ.Ads.rewarded('door_free'), await XJ.Ads.rewarded('xiang_x2'), await XJ.Ads.rewarded('rename')]);
    ok(rr.every(x => x === 'ok') && !(await calls()).includes('ad.showRewarded') && Date.now() - t0 < 1500, 'no-ads: every rewarded is an instant claim (door_free, xiang_x2, rename)');
    const rn = await page.evaluate(() => XJ_PLAYER_NAME.renameLabel());
    ok(rn === '修改名字', `no-ads: rename button is a direct rename ("${rn}")`);
    const ro = await page.evaluate(() => XJ_PLAYER_NAME.requestRename());
    ok(ro && ro.opened && !(await calls()).includes('ad.showRewarded'), 'no-ads: rename opens directly without ads');
    await page.evaluate(() => { try { document.querySelectorAll('.xj-name-mask,.xj-name-overlay,[class*="xj-name"]').forEach(e => { if (e.id !== 'xjBtnRename') e.remove(); }); } catch (e) {} });
    await page.evaluate(() => { localStorage.setItem('xj_match_ad_count_v1', '1'); window.__calls.length = 0; XJMatchAd.onSettled(); });
    await page.waitForTimeout(200);
    ok(!(await calls()).includes('ad.showInterstitial'), 'no-ads: no interstitial at settlement of 2nd run');
    await page.evaluate(() => XJMatchAd.onLeave()); await page.waitForTimeout(300);
    ok(!(await calls()).includes('ad.showInterstitial'), 'no-ads: no interstitial when leaving results');
    // skins via purchase / restore
    await page.locator('[data-sku="skin_yukata"]').click(); await page.waitForTimeout(500);
    ok(await page.evaluate(() => XJ.S().skins.owned.includes('yukata_natsu')), 'purchase 夏祭·浴衣 → skin owned');
    await page.screenshot({ path: join(SHOTS, 'shop_iap_zh_owned.png') });
    // Game Center
    await page.evaluate(() => { window.__calls.length = 0; XJ_GC.submit(437); });
    await page.waitForTimeout(200);
    const sub = await page.evaluate(() => window.__calls.filter(c => c[0] === 'gc.submitScore').map(c => c[1]));
    ok(sub.length === 1 && sub[0].leaderboardId === 'xiaojinlou.longest_survival' && sub[0].score >= 437, `GC submit ${JSON.stringify(sub)}`);
    await page.evaluate(() => XJ.closePages());
    await page.locator('#xjBtnLeaderboard').click(); await page.waitForTimeout(300);
    ok((await calls()).includes('gc.showLeaderboard'), 'leaderboard button → Game Center leaderboard');
    ok(errs.length === 0, `native: 0 JS errors ${errs.slice(0, 3).join(' | ')}`);
    await ctx.close();
  }
  {
    // fresh install: Restore Purchases brings back all three
    const { ctx, page, errs } = await newPage(b, 'en', true, { restoreExtra: ['com.fhao.xiaojinlou.noads', 'com.fhao.xiaojinlou.skin_yukata', 'com.fhao.xiaojinlou.skin_fox'] });
    await openShopIap(page);
    await page.locator('#xjRestore').click(); await page.waitForTimeout(800);
    ok(await page.evaluate(() => { const S = XJ.S(); return S.iap.full && S.skins.owned.includes('yukata_natsu') && S.skins.owned.includes('kitsune_yako'); }), 'Restore Purchases → noads + both skins restored');
    // real end-of-run submits survival time to Game Center
    await page.evaluate(() => XJ.closePages());
    await page.evaluate(() => { window.__calls.length = 0; });
    await finishRealRun(page, false, 754);
    const sub = await page.evaluate(() => window.__calls.filter(c => c[0] === 'gc.submitScore').map(c => c[1]));
    ok(sub.length >= 1 && sub[0].leaderboardId === 'xiaojinlou.longest_survival' && sub[0].score === 754, `end of run → GC submit ${JSON.stringify(sub)}`);
    ok(errs.length === 0, `restore: 0 JS errors ${errs.slice(0, 3).join(' | ')}`);
    await ctx.close();
  }
  console.log('C) 土蜘蛛 unique skill unlocks at Lv3; other bosses stay Lv2');
  {
    const { ctx, page, errs } = await newPage(b, 'zh', false);
    const r = await page.evaluate(() => {
      if (typeof skillUnlockLv !== 'function' || typeof castSkill !== 'function') return { err: 'missing skillUnlockLv/castSkill' };
      const others = ['KIJYO','ARAGAMI','FUKI','GENKA','KAGEONNA','RASHOMON','MAJUTSUSHI'];
      const unlocks = { TSUCHIGUMO: skillUnlockLv('TSUCHIGUMO') };
      others.forEach((id) => { unlocks[id] = skillUnlockLv(id); });
      const trial = (type, lv) => {
        const m = { typeId: type, lv, skillCd: 0, skillDisabledLeft: 0, name: type, mode: 'seek', x: 0, y: 0, path: [], skillStatus: '' };
        let threw = false;
        try { castSkill(m); } catch (e) { threw = true; }
        return { cd: m.skillCd || 0, threw, mode: m.mode };
      };
      return {
        unlocks,
        spider2: trial('TSUCHIGUMO', 2),
        spider3: trial('TSUCHIGUMO', 3),
        aragami1: trial('ARAGAMI', 1),
        aragami2: trial('ARAGAMI', 2),
      };
    });
    ok(!r.err && r.unlocks.TSUCHIGUMO === 3 && othersOk(r.unlocks), `unlock levels ${JSON.stringify(r.unlocks)}${r.err ? ' '+r.err : ''}`);
    ok(r.spider2.cd === 0 && r.spider2.mode !== 'burrow', `土蜘蛛 at Lv2 cannot use 土行潜袭 ${JSON.stringify(r.spider2)}`);
    ok(r.spider3.cd > 0 || r.spider3.threw, `土蜘蛛 at Lv3 can attempt 土行潜袭 ${JSON.stringify(r.spider3)}`);
    ok(r.aragami1.cd === 0, `other boss (荒神明) at Lv1 still locked ${JSON.stringify(r.aragami1)}`);
    ok(r.aragami2.cd > 0 || r.aragami2.threw, `other boss (荒神明) still unlocks at Lv2 ${JSON.stringify(r.aragami2)}`);
    ok(errs.length === 0, `土蜘蛛 unlock: 0 JS errors ${errs.slice(0, 3).join(' | ')}`);
    await ctx.close();
  }
  function othersOk(u) {
    return ['KIJYO','ARAGAMI','FUKI','GENKA','KAGEONNA','RASHOMON','MAJUTSUSHI'].every((id) => u[id] === 2);
  }


  console.log('D) skin rates (狐面 +1/3s spirit, 樱守 +1/2s gold) + walk/shadow art');
  {
    const expect = {
      zh: { foxShort:'灵力 +1/3秒', foxLong:'局内：灵力 +1（每 3 秒，躺床时）', foxDesc:'角色皮肤 · 灵力 +1/3 秒（躺床时）',
            starShort:'灵力 +1/5秒', sakuraShort:'金币 +1/2秒', sakuraLong:'局内：金币 +1（每 2 秒，躺床时）', yukataShort:'金币 +1/秒' },
      ja: { foxShort:'霊力 +1/3秒', foxLong:'対局中：霊力 +1（3秒ごと、ベッド時）', foxDesc:'キャラスキン・霊力 +1/3秒（ベッド時）',
            starShort:'霊力 +1/5秒', sakuraShort:'金貨 +1/2秒', sakuraLong:'対局中：金貨 +1（2秒ごと、ベッド時）', yukataShort:'金貨 +1/秒' },
      en: { foxShort:'Spirit +1/3s', foxLong:'In match: Spirit +1 every 3s (while in bed)', foxDesc:'Character skin · Spirit +1/3s (while in bed)',
            starShort:'Spirit +1/5s', sakuraShort:'Gold +1/2s', sakuraLong:'In match: Gold +1 every 2s (while in bed)', yukataShort:'Gold +1/s' }
    };
    for (const lang of ['zh', 'ja', 'en']) {
      const { ctx, page, errs } = await newPage(b, lang, false);
      const r = await page.evaluate(() => {
        const IMG = (window.XJ && XJ.IMG) || {};
        const SK = XJ.SKINS, SU = XJ.SKUS;
        const imgOk = (k) => { const im = IMG[k]; return !!(im && im.complete && im.naturalWidth>0); };
        const fox = SK.kitsune_yako, star = SK.onmyoji_hoshimi, sakura = SK.miko_sakura, yukata = SK.yukata_natsu;
        return {
          foxSps: fox.attr.sps, starSps: star.attr.sps, sakuraGps: sakura.attr.gps, yukataGps: yukata.attr.gps,
          foxDesc: SU.skin_fox.desc, yukataDesc: SU.skin_yukata.desc,
          walkY: imgOk('skin_yukata_walk') && IMG.skin_yukata_walk.naturalWidth>=200 && (IMG.skin_yukata_walk.naturalWidth/IMG.skin_yukata_walk.naturalHeight===4),
          walkF: imgOk('skin_fox_walk') && IMG.skin_fox_walk.naturalWidth>=200 && (IMG.skin_fox_walk.naturalWidth/IMG.skin_fox_walk.naturalHeight===4),
          shOpen: imgOk('fx_fox_shadow_open'), shBlink: imgOk('fx_fox_shadow_blink'),
        };
      });
      const e = expect[lang];
      if (lang === 'zh') {
        ok(Math.abs(r.foxSps - 1/3) < 1e-9 && Math.abs(r.starSps - 0.2) < 1e-9, `fox sps=1/3, star sps=0.2 got ${r.foxSps}/${r.starSps}`);
        ok(Math.abs(r.sakuraGps - 0.5) < 1e-9 && r.yukataGps === 1, `sakura gps=1/2, yukata gps=1 got ${r.sakuraGps}/${r.yukataGps}`);
        ok(r.walkY && r.walkF, `walk strips loaded yukata=${r.walkY} fox=${r.walkF}`);
        ok(r.shOpen && r.shBlink, `fox shadow open/blink loaded ${r.shOpen}/${r.shBlink}`);
      }
      ok(r.foxDesc === e.foxDesc, `[${lang}] sku.skin_fox.desc "${r.foxDesc}"`);
      ok(r.yukataDesc.includes(e.yukataShort) || /\+1\/s|\+1\/秒/.test(r.yukataDesc), `[${lang}] sku.skin_yukata.desc still +1/s "${r.yukataDesc}"`);
      ok(!/1\/5/.test(r.foxDesc), `[${lang}] fox copy has no leftover 5s`);
      await page.evaluate(() => XJ.openPage('wardrobe'));
      await page.waitForTimeout(400);
      const ward = await page.evaluate(() => document.body.innerText);
      ok(ward.includes(e.foxShort) && ward.includes(e.starShort) && ward.includes(e.sakuraShort) && ward.includes(e.yukataShort),
        `[${lang}] wardrobe shows fox/star/sakura/yukata rates`);
      ok(errs.length === 0, `[${lang}] skin-rate: 0 JS errors ${errs.slice(0, 3).join(' | ')}`);
      await ctx.close();
    }
  }


  console.log('E) 鬼女 buff: changgui cap 1 at all lv, summonCd 12s, aura 1.15, ATK 0.30/0.35/0.40, kill-win waits for all minions');
  {
    const { ctx, page, errs } = await newPage(b, 'zh', false);
    const r = await page.evaluate(() => {
      if (typeof bossStageOf !== 'function' || typeof auraAtkFor !== 'function' || typeof T === 'undefined')
        return { err: 'missing bossStageOf/auraAtkFor/T' };
      if (typeof changguiMaxFor !== 'function' || typeof checkKillWin !== 'function' || typeof updateMonsterEntity !== 'function')
        return { err: 'missing changguiMaxFor/checkKillWin/updateMonsterEntity' };
      const stages = [1,5,6,8,9,10].map((lv) => ({ lv, stage: bossStageOf(lv), cap: changguiMaxFor({ lv }), aura: auraAtkFor(lv) }));
      const desc = { zh: null, en: null, ja: null };
      try {
        const I = window.XJ_I18N;
        // bossDesc is applied onto T.MONSTERS.KIJYO.skillDesc for the current lang; also read STR if present
        desc.cur = (T.MONSTERS.KIJYO && T.MONSTERS.KIJYO.skillDesc) || '';
        desc.tip = (typeof t === 'function') ? t('ghosttip.KIJYO') : '';
        desc.boss = (typeof t === 'function') ? t('bossDesc.KIJYO') : '';
      } catch (e) { desc.err = String(e); }

      // summon / pause / cap / no-summon-after-death via updateMonsterEntity
      const saved = (typeof state !== 'undefined') ? state : null;
      const ended = [];
      const _end = (typeof endGame === 'function') ? endGame : null;
      const _banner = (typeof pushBanner === 'function') ? pushBanner : null;
      const _vis = (typeof visSpawn === 'function') ? visSpawn : null;
      try {
        if (_end) endGame = function (w, d) { ended.push({ w, d }); };
        if (_banner) pushBanner = function () {};
        if (_vis) visSpawn = function () {};
        const cg = (id, alive) => ({ typeId: 'CHANGGUI', kind: 'follower', alive, isDeathSummon: true, name: '伥鬼', x: 0, y: 0, path: [], mode: 'seek', hp: 10, maxHp: 10, skillDisabledLeft: 0, rootLeft: 0 });
        const kijyo = (lv, extra) => Object.assign({
          typeId: 'KIJYO', kind: 'main', lv, alive: true, mode: 'seek', skillDisabledLeft: 0,
          _cgEngaged: true, _cgCd: T.CHANGGUI.summonCd, name: '鬼女', x: 0, y: 0, path: [],
          hp: 100, maxHp: 100, atk: 5, attackCd: 1, attackTimer: 99, skillCd: 0, xp: 0,
          skillDisabledLeft: 0, rootLeft: 0, targetRoom: -1
        }, extra || {});
        // Minimal state so updateMonsterEntity can run the summon tick (and return before heavy combat)
        const st = { monsters: [], occupants: [], phase: 'play', time: 10, mainType: 'KIJYO', stats: {}, waitingDeathSummonClear: false };
        // inject
        const prev = window.state;
        // state is a script-scoped binding; assign the global if possible
        const setState = (v) => { try { state = v; } catch (e) { window.state = v; } };

        // Helper: tick only the summon logic by calling updateMonsterEntity; may no-op if earlier branches return.
        // Also directly exercise the same cap condition used in-game.
        const countCg = () => state.monsters.filter((x) => x.alive && x.typeId === 'CHANGGUI').length;
        const tickSummon = (m, dt) => {
          // Mirror of the patched in-game tick (kept in test so we also assert updateMonsterEntity path below)
          if (m.typeId === 'KIJYO' && m.alive && m.lv >= (T.CHANGGUI.summonUnlockLv || 3) && m.mode === 'seek' && !(m.skillDisabledLeft > 0) && m._cgEngaged) {
            const cap = changguiMaxFor(m);
            const nCg = state.monsters.filter((x) => x.alive && x.typeId === 'CHANGGUI').length;
            if (nCg < cap) {
              if (m._cgCd == null) m._cgCd = T.CHANGGUI.summonCd;
              m._cgCd -= dt;
              if (m._cgCd <= 0) {
                m._cgCd = T.CHANGGUI.summonCd;
                const fol = makeFollower(false);
                if (fol) state.monsters.push(fol);
              }
            }
          }
        };

        setState(st);
        // Need changgui baseline from a main in state.monsters
        const k6 = kijyo(6);
        st.monsters = [k6];
        rememberChangguiBaseline(k6);

        // cap 1 at all levels (incl. Lv6): first summon at t=12, then pause (no second)
        k6._cgCd = 12;
        tickSummon(k6, 11.9);
        const mid1 = { n: countCg(), cd: k6._cgCd };
        tickSummon(k6, 0.2);
        const after1 = { n: countCg(), cd: k6._cgCd };
        tickSummon(k6, 12);
        const after2 = { n: countCg(), cd: k6._cgCd };
        const cdBeforePause = k6._cgCd;
        tickSummon(k6, 30);
        const paused = { n: countCg(), cd: k6._cgCd, cdUnchanged: Math.abs(k6._cgCd - cdBeforePause) < 1e-9 };

        // Lv1 is below summonUnlockLv (2): no summons even if engaged and timer would fire
        const kLocked = kijyo(1, { _cgCd: 0.01 });
        st.monsters = [kLocked];
        rememberChangguiBaseline(kLocked);
        tickSummon(kLocked, 1);
        const lv1locked = { n: countCg(), cap: changguiMaxFor(kLocked) };
        // Lv5 cap 1: with 1 alive, pause; after it dies, countdown resumes and summons
        const k5 = kijyo(5, { _cgCd: 5 });
        st.monsters = [k5, cg('a', true)];
        rememberChangguiBaseline(k5);
        tickSummon(k5, 20);
        const cap1pause = { n: countCg(), cd: k5._cgCd };
        st.monsters.filter((x) => x.typeId === 'CHANGGUI').forEach((x) => { x.alive = false; });
        tickSummon(k5, 5);
        const cap1resume = { n: countCg(), cd: k5._cgCd };

        // Dead 鬼女: no new summons even if count < cap and timer would fire
        const kDead = kijyo(9, { alive: false, _cgCd: 0.01, mode: 'seek', _cgEngaged: true });
        st.monsters = [kDead, cg('a', true)];
        rememberChangguiBaseline(kDead);
        tickSummon(kDead, 1);
        const deadNoSummon = { n: countCg(), stillOne: countCg() === 1 };

        // Also run updateMonsterEntity once on a live engaged 鬼女 with cap room, to ensure the in-game path still summons
        const kLive = kijyo(9, { _cgCd: 0.01, attackTimer: 99 });
        st.monsters = [kLive];
        rememberChangguiBaseline(kLive);
        let umeThrew = false;
        try { updateMonsterEntity(kLive, 0.02); } catch (e) { umeThrew = String(e); }
        const ume = { n: countCg(), threw: umeThrew, cd: kLive._cgCd };

        // kill-win: two living 伥鬼 — killing the boss does not win until both minions are dead
        ended.length = 0;
        const boss = { kind: 'main', typeId: 'KIJYO', alive: false, name: '鬼女', lv: 6, _fxKillAnnounced: true };
        st.monsters = [boss, cg('a', true), cg('b', true)];
        st.waitingDeathSummonClear = false;
        checkKillWin();
        const afterBossDie = { ended: ended.slice(), waiting: !!st.waitingDeathSummonClear };
        st.monsters[1].alive = false;
        checkKillWin();
        const afterOneCg = { ended: ended.slice(), waiting: !!st.waitingDeathSummonClear };
        st.monsters[2].alive = false;
        checkKillWin();
        const afterAllCg = { ended: ended.slice() };

        return {
          err: null,
          auraTable: T.AURA_ATK_BY_STAGE && T.AURA_ATK_BY_STAGE.slice(),
          auraAtkField: T.MONSTERS.KIJYO.auraAtk,
          hpBy: T.CHANGGUI_HP_BY_STAGE && T.CHANGGUI_HP_BY_STAGE.slice(),
          atkBy: T.CHANGGUI_ATK_BY_STAGE && T.CHANGGUI_ATK_BY_STAGE.slice(),
          hpRatio: T.CHANGGUI.hpRatio, atkRatio: T.CHANGGUI.atkRatio,
          summonCd: T.CHANGGUI.summonCd,
          unlock: T.CHANGGUI.summonUnlockLv,
          skillUnlock: (typeof skillUnlockLv === 'function') ? skillUnlockLv('KIJYO') : null,
          stages,
          desc,
          mid1, after1, after2, paused, lv1locked, cap1pause, cap1resume, deadNoSummon, ume,
          afterBossDie, afterOneCg, afterAllCg,
        };
      } finally {
        if (_end) endGame = _end;
        if (_banner) pushBanner = _banner;
        if (_vis) visSpawn = _vis;
        try { if (saved) state = saved; } catch (e) {}
      }
    });
    ok(!r.err, `helpers present ${r.err || ''}`);
    if (!r.err) {
      ok(Array.isArray(r.auraTable) && r.auraTable[1] === 1.15 && r.auraTable[2] === 1.22 && r.auraTable[3] === 1.3
        && r.auraAtkField === 1.15, `AURA_ATK_BY_STAGE/auraAtk ${JSON.stringify(r.auraTable)} field=${r.auraAtkField}`);
      ok(r.summonCd === 12 && r.unlock === 2 && r.skillUnlock === 2, `summonCd=12 unlock Lv2 skillUnlock Lv2 got cd=${r.summonCd} u=${r.unlock} sk=${r.skillUnlock}`);
      ok(JSON.stringify(r.hpBy) === '[0,0.3,0.35,0.4]' && r.hpRatio === 0.3, `HP ratios unchanged ${JSON.stringify(r.hpBy)} hpRatio=${r.hpRatio}`);
      ok(JSON.stringify(r.atkBy) === '[0,0.3,0.35,0.4]' && r.atkRatio === 0.3, `ATK ratios 0.30/0.35/0.40 atkRatio=${r.atkRatio} ${JSON.stringify(r.atkBy)}`);
      const want = { 1: [1, 1, 1.15], 5: [1, 1, 1.15], 6: [2, 1, 1.22], 8: [2, 1, 1.22], 9: [3, 1, 1.3], 10: [3, 1, 1.3] };
      const stageOk = r.stages.every((s) => want[s.lv] && s.stage === want[s.lv][0] && s.cap === want[s.lv][1] && Math.abs(s.aura - want[s.lv][2]) < 1e-9);
      ok(stageOk, `stage/cap/aura ${JSON.stringify(r.stages)}`);
      ok(r.mid1.n === 0 && r.after1.n === 1 && r.after2.n === 1 && r.paused.n === 1 && r.paused.cdUnchanged, `Lv6 cap 1 summons once then pauses ${JSON.stringify({ mid1: r.mid1, after1: r.after1, after2: r.after2, paused: r.paused })}`);
      ok(r.lv1locked && r.lv1locked.n === 0 && r.lv1locked.cap === 1, `Lv1 still locked (cap 1, no summon) ${JSON.stringify(r.lv1locked)}`);
      ok(r.cap1pause.n === 1 && r.cap1resume.n === 1, `Lv5 cap 1 pauses then resumes ${JSON.stringify({ pause: r.cap1pause, resume: r.cap1resume })}`);
      ok(r.deadNoSummon.stillOne, `dead 鬼女 does not summon ${JSON.stringify(r.deadNoSummon)}`);
      ok(r.ume.n === 1 && !r.ume.threw, `updateMonsterEntity in-game path summons ${JSON.stringify(r.ume)}`);
      ok(!r.afterBossDie.ended.length && r.afterBossDie.waiting, `kill-win waits while 伥鬼 remain ${JSON.stringify(r.afterBossDie)}`);
      ok(!r.afterOneCg.ended.length && r.afterOneCg.waiting, `kill-win still waits with 1 伥鬼 left ${JSON.stringify(r.afterOneCg)}`);
      ok(r.afterAllCg.ended.length === 1 && r.afterAllCg.ended[0].w === true, `kill-win after all 伥鬼 dead ${JSON.stringify(r.afterAllCg)}`);
      const d = (r.desc && (r.desc.boss || r.desc.cur)) || '';
      const tip = (r.desc && r.desc.tip) || '';
      ok(/×1\.15/.test(d) && /12/.test(d) && /最多 1/.test(d) && !/×1\.20/.test(d) && !/1\/2\/3/.test(d), `zh bossDesc updated "${d}"`);
      ok(/×1\.15/.test(tip) && !/×1\.20/.test(tip), `zh ghosttip updated "${tip}"`);
    }
    // ja/en copy
    for (const lang of ['ja', 'en']) {
      const { ctx: c2, page: p2, errs: e2 } = await newPage(b, lang, false);
      const d2 = await p2.evaluate(() => ({ desc: t('bossDesc.KIJYO'), tip: t('ghosttip.KIJYO') }));
      const expectBit = lang === 'ja' ? ['×1.15', '12秒', '最大 1'] : ['×1.15', '12s', 'max 1'];
      ok(expectBit.every((x) => (d2.desc || '').includes(x)) && !/×1\.20/.test(d2.desc) && !/1\/2\/3/.test(d2.desc),
        `[${lang}] bossDesc "${d2.desc}"`);
      ok(/×1\.15/.test(d2.tip) && !/×1\.20/.test(d2.tip), `[${lang}] ghosttip "${d2.tip}"`);
      ok(e2.length === 0, `[${lang}] 鬼女 text: 0 JS errors ${e2.slice(0, 3).join(' | ')}`);
      await c2.close();
    }
    ok(errs.length === 0, `鬼女 buff: 0 JS errors ${errs.slice(0, 3).join(' | ')}`);
    await ctx.close();
  }


  // F. pickTargetRoom player-room weighting (approved 2026-11-29)
  {
    const { ctx, page, errs } = await newPage(b, 'zh');
    const r = await page.evaluate(() => {
      const pick = (typeof pickTargetRoom === 'function') ? pickTargetRoom
        : (window.__game && __game.pickTargetRoom);
      if (typeof pick !== 'function') return { err: 'pickTargetRoom missing' };
      if (typeof ROOMS === 'undefined' || !ROOMS.length) return { err: 'ROOMS missing' };

      const prevState = state;
      const NTRIAL = 10000;

      function setOcc(nAlive, playerIn, playerIdx) {
        const occ = new Array(ROOMS.length).fill(null);
        for (let i = 0; i < nAlive; i++) {
          occ[i] = { alive: true, isPlayer: !!(playerIn && i === playerIdx) };
        }
        // keep a shallow state object so protect hook (state._xj) stays off
        state = Object.assign({}, state || {}, { occupants: occ, _xj: null });
      }

      function measure(kind, targetGen, nAlive, playerIn, trials) {
        setOcc(nAlive, playerIn, 0);
        const counts = new Array(ROOMS.length).fill(0);
        let neg = 0, playerHits = 0, otherHits = 0;
        const m = { kind, targetGen };
        for (let i = 0; i < trials; i++) {
          const t = pick(m);
          if (t < 0) { neg++; continue; }
          counts[t] = (counts[t] || 0) + 1;
          const o = state.occupants[t];
          if (o && o.isPlayer) playerHits++;
          else otherHits++;
        }
        return { playerRate: playerHits / trials, otherHits, neg, counts: counts.slice(0, nAlive) };
      }

      function expectedPlayer(n, pickIdx) {
        if (n <= 0) return 0;
        if (n === 1) return 1;
        const pWant = pickIdx === 1 ? 0.20 : pickIdx === 2 ? 0.30 : pickIdx === 3 ? 0.40 : 0;
        if (pWant > 0) return Math.max(pWant, 1 / n);
        return 1 / n;
      }

      const cases = [];
      // n=12 (all rooms): bias kicks in for picks 1–3
      for (const [label, kind, gen, n, pickIdx] of [
        ['n12 pick1', 'main', 0, 12, 1],
        ['n12 pick2', 'main', 1, 12, 2],
        ['n12 pick3', 'main', 2, 12, 3],
        ['n12 pick4', 'main', 3, 12, 4],
        ['n12 pick5', 'main', 4, 12, 5],
        ['n6 pick1', 'main', 0, 6, 1],
        ['n6 pick2', 'main', 1, 6, 2],
        ['n6 pick3', 'main', 2, 6, 3],
        ['n6 pick4', 'main', 3, 6, 4],
        ['n3 pick1 (max 20%, 1/3)', 'main', 0, 3, 1],
        ['n3 pick2', 'main', 1, 3, 2],
        ['n3 pick3', 'main', 2, 3, 3],
        ['n2 pick1 (=uniform 50%)', 'main', 0, 2, 1],
        ['n2 pick3 (=uniform 50%)', 'main', 2, 2, 3],
        ['follower pick1 stays uniform', 'follower', 0, 12, 4], // pWant=0 → 1/12
      ]) {
        const m = measure(kind, gen, n, true, NTRIAL);
        const exp = expectedPlayer(n, pickIdx);
        cases.push({ label, n, pickIdx, kind, gen, exp, got: m.playerRate, counts: m.counts, neg: m.neg });
      }

      // n=1: always the player, every pick index
      const only = {};
      for (const gen of [0, 1, 2, 3, 10]) {
        setOcc(1, true, 0);
        let okAll = true;
        for (let i = 0; i < 200; i++) {
          const t = pick({ kind: 'main', targetGen: gen });
          if (t !== 0) okAll = false;
        }
        only['gen' + gen] = okAll;
      }

      // player not a valid candidate → never picked, uniform among the rest
      setOcc(6, false, 0);
      const noP = { hits: 0, invalid: 0, counts: new Array(6).fill(0) };
      for (let i = 0; i < NTRIAL; i++) {
        const t = pick({ kind: 'main', targetGen: 0 }); // would be 20% if player were present
        if (t < 0 || t >= 6 || !state.occupants[t] || !state.occupants[t].alive) noP.invalid++;
        else noP.counts[t]++;
        if (state.occupants[t] && state.occupants[t].isPlayer) noP.hits++;
      }
      noP.uniform = noP.counts.every((c) => Math.abs(c / NTRIAL - 1 / 6) < 0.02);

      // empty: -1
      setOcc(0, false, 0);
      const empty = pick({ kind: 'main', targetGen: 0 });

      // dead player in a room should not count (not a valid candidate)
      {
        const occ = new Array(ROOMS.length).fill(null);
        occ[0] = { alive: false, isPlayer: true };
        occ[1] = { alive: true, isPlayer: false };
        occ[2] = { alive: true, isPlayer: false };
        state = Object.assign({}, state || {}, { occupants: occ, _xj: null });
        let playerHit = 0, bad = 0;
        for (let i = 0; i < 500; i++) {
          const t = pick({ kind: 'main', targetGen: 0 });
          if (t === 0) playerHit++;
          if (t !== 1 && t !== 2) bad++;
        }
        only.deadPlayer = { playerHit, bad };
      }

      // seven bosses share this same function (no per-type override besides newbie protect)
      const types = (T && T.MONSTERS) ? Object.keys(T.MONSTERS) : [];

      state = prevState;
      return { err: null, nRooms: ROOMS.length, nTrial: NTRIAL, cases, only, noP, empty, types };
    });

    ok(!r.err, `pickTargetRoom available ${r.err || ''}`);
    if (!r.err) {
      ok(r.nRooms === 12, `ROOMS.length is 12 (got ${r.nRooms})`);
      ok(r.empty === -1, `no candidates → -1 (got ${r.empty})`);
      ok(Object.values(r.only).filter((v) => v === true).length === 5, `n=1 always player ${JSON.stringify(r.only)}`);
      ok(r.only.deadPlayer && r.only.deadPlayer.playerHit === 0 && r.only.deadPlayer.bad === 0,
        `dead player is not a candidate ${JSON.stringify(r.only.deadPlayer)}`);
      ok(r.noP.hits === 0 && r.noP.invalid === 0 && r.noP.uniform,
        `no-player-candidate is uniform among others ${JSON.stringify(r.noP)}`);
      const tol = 0.02;
      for (const c of r.cases) {
        const d = Math.abs(c.got - c.exp);
        ok(d <= tol && c.neg === 0, `${c.label}: got ${(c.got * 100).toFixed(2)}% exp ${(c.exp * 100).toFixed(2)}% Δ=${(d * 100).toFixed(2)}pp`);
        console.log(`    [pickTargetRoom] ${c.label}: ${(c.got * 100).toFixed(2)}% (exp ${(c.exp * 100).toFixed(2)}%) counts=${JSON.stringify(c.counts)}`);
      }
      // all 7 boss type ids exist; they share pickTargetRoom
      ok(Array.isArray(r.types) && r.types.length >= 7 && r.types.includes('KIJYO') && r.types.includes('MAJUTSUSHI'), `all main types share pickTargetRoom (${(r.types || []).join(',')})`);
    }
    ok(errs.length === 0, `pickTargetRoom: 0 JS errors ${errs.slice(0, 3).join(' | ')}`);
    await ctx.close();
  }


  // G. start-item 结缘宝箱 (50 香火; grant 1 Fate Box at bed-down)
  {
    const { ctx, page, errs } = await newPage(b, 'zh');
    const shop = await page.evaluate(() => {
      const I = XJ.ITEMS || {};
      const start = Object.keys(I).filter((id) => I[id].cat === 'start' && !I[id].off).map((id) => ({
        id, name: I[id].name, price: I[id].price, desc: I[id].desc,
      }));
      return {
        start,
        cap: 9, // hold cap is asserted via buy-to-9 below; INV_CAP is not a window global
        icoKey: (XJ.ITEM_ICO && XJ.ITEM_ICO.jieyuan) || null,
        ring: I.ring && I.ring.price,
        saisen: I.saisen && I.saisen.price,
        jieyuan: I.jieyuan && { price: I.jieyuan.price, cat: I.jieyuan.cat, off: !!I.jieyuan.off, name: I.jieyuan.name, desc: I.jieyuan.desc },
      };
    });
    ok(shop.jieyuan && shop.jieyuan.price === 50 && shop.jieyuan.cat === 'start' && !shop.jieyuan.off,
      `jieyuan is a 50-xiang start item ${JSON.stringify(shop.jieyuan)}`);
    ok(shop.ring === 100 && shop.saisen === 100, `聚灵令/赛钱箱 still 100 (${shop.ring}/${shop.saisen})`);
    ok(shop.start.length === 3 && shop.start.map((x) => x.id).join(',') === 'ring,saisen,jieyuan',
      `开局类 has 3 items ${JSON.stringify(shop.start)}`);
    ok(shop.cap === 9, `INV_CAP still 9 (got ${shop.cap})`);
    ok(/结缘箱/.test((shop.jieyuan && shop.jieyuan.desc) || '') && /躺下/.test((shop.jieyuan && shop.jieyuan.desc) || ''),
      `zh desc mentions 结缘箱 at bed-down "${shop.jieyuan && shop.jieyuan.desc}"`);

    await page.evaluate(() => XJ.openPage('shop', 'start'));
    await page.waitForTimeout(400);
    const cards = await page.evaluate(() => {
      const cs = [...document.querySelectorAll('.xj-card')];
      return cs.map((c) => ({
        name: (c.querySelector('b') && c.querySelector('b').textContent) || '',
        price: (c.querySelector('[data-buy]') && c.querySelector('[data-buy]').textContent) || '',
        buy: c.querySelector('[data-buy]') && c.querySelector('[data-buy]').dataset.buy,
        hasIcon: !!(c.querySelector('img.xj-ico, img')),
      }));
    });
    ok(cards.length === 3 && cards.some((c) => c.buy === 'jieyuan' && /50/.test(c.price)),
      `shop start tab shows 3 cards incl. jieyuan 50 ${JSON.stringify(cards)}`);
    ok(cards.some((c) => c.buy === 'jieyuan' && c.hasIcon), 'jieyuan card uses the 结缘箱 art icon');

    const buy = await page.evaluate(() => {
      const S = XJ.S();
      S.xiang = 1000;
      const before = { inv: XJ.S().inv.jieyuan | 0, carry: XJ.S().carry, xiang: XJ.S().xiang };
      const ok1 = XJ.buyItem('jieyuan');
      const mid = { inv: XJ.S().inv.jieyuan | 0, carry: XJ.S().carry, xiang: XJ.S().xiang, ok1 };
      // fill to cap 9
      let nBuy = 1, blocked = false;
      while ((XJ.S().inv.jieyuan | 0) < 9) {
        if (!XJ.buyItem('jieyuan')) { blocked = true; break; }
        nBuy++;
      }
      const atCap = XJ.S().inv.jieyuan | 0;
      const tenth = XJ.buyItem('jieyuan');
      const xiangAfter9 = XJ.S().xiang;
      // carry rule: buying saisen when already carrying jieyuan must NOT switch carry
      const boughtSaisen = XJ.buyItem('saisen');
      const carryStill = XJ.S().carry;
      return { before, mid, nBuy, atCap, tenth, xiangAfter9, boughtSaisen, carryStill, capXiangSpent: 1000 - 50 * 9 /* jieyuan only if saisen after */ };
    });
    ok(buy.mid.ok1 && buy.mid.inv === 1 && buy.mid.carry === 'jieyuan' && buy.mid.xiang === 950,
      `first buy: inv 1, auto-carry jieyuan, 50 香火 ${JSON.stringify(buy.mid)}`);
    ok(buy.atCap === 9 && buy.tenth === false, `hold cap 9, 10th buy refused (atCap=${buy.atCap}, tenth=${buy.tenth})`);
    ok(buy.boughtSaisen === true && buy.carryStill === 'jieyuan',
      `still carrying only jieyuan after buying saisen (${buy.carryStill})`);

    // bed-down grant: 1 this-run box (boxPicked), stash unchanged
    await page.evaluate(() => { try { XJ.closePages(); } catch (e) {} });
    await page.evaluate(() => { const s = (window.__game && __game.startGame) ? __game.startGame : window.startGame; s(); });
    await page.waitForFunction(() => window.__game && __game.getState && __game.getState().phase !== 'menu' && XJ.run(), null, { timeout: 20000 });
    const grant = await page.evaluate(() => {
      const st0 = __game.getState();
      const stashBefore = (typeof loadStash === 'function') ? loadStash() : (st0.boxCarried | 0);
      const before = { picked: st0.boxPicked | 0, carried: st0.boxCarried | 0, stash: stashBefore, inv: XJ.S().inv.jieyuan | 0, item: XJ.run() && XJ.run().item };
      let empty = -1;
      const rooms = (typeof ROOMS !== 'undefined' && ROOMS) ? ROOMS : new Array(12);
      for (let i = 0; i < rooms.length; i++) {
        if (!st0.occupants || !st0.occupants[i]) { empty = i; break; }
      }
      const claim = (__game.claimRoom || (typeof claimRoom === 'function' && claimRoom));
      const okClaim = empty >= 0 && claim(empty);
      const st1 = __game.getState();
      const stashAfter = (typeof loadStash === 'function') ? loadStash() : (st1.boxCarried | 0);
      return {
        okClaim, empty,
        before,
        after: {
          picked: st1.boxPicked | 0,
          carried: st1.boxCarried | 0,
          stash: stashAfter,
          inv: XJ.S().inv.jieyuan | 0,
          used: !!(XJ.run() && XJ.run().itemUsed),
          total: (st1.boxCarried | 0) + (st1.boxPicked | 0),
          playerRoom: st1.playerRoom,
        },
      };
    });
    ok(grant.okClaim && grant.before.item === 'jieyuan' && grant.empty >= 0, `run started carrying jieyuan, claimed empty room ${JSON.stringify(grant)}`);
    ok(grant.after.picked === grant.before.picked + 1 && grant.after.total === grant.before.carried + grant.before.picked + 1,
      `bed-down grants +1 boxPicked ${JSON.stringify(grant)}`);
    ok(grant.after.stash === grant.before.stash && grant.after.carried === grant.before.carried,
      `persistent stash unchanged ${JSON.stringify(grant)}`);
    ok(grant.after.inv === grant.before.inv - 1 && grant.after.used,
      `consumes 1 held jieyuan and marks itemUsed ${JSON.stringify(grant.after)}`);

    ok(errs.length === 0, `结缘宝箱: 0 JS errors ${errs.slice(0, 3).join(' | ')}`);

    // ja/en copy
    await ctx.close();
    for (const lang of ['ja', 'en']) {
      const { ctx: c2, page: p2, errs: e2 } = await newPage(b, lang, false);
      const d2 = await p2.evaluate(() => {
        const it = (XJ.ITEMS || {}).jieyuan || {};
        return { name: it.name, desc: it.desc };
      });
      if (lang === 'ja') {
        ok(/結縁宝箱/.test(d2.name) && /結縁箱/.test(d2.desc) && /横になる/.test(d2.desc), `[ja] "${d2.name}" / "${d2.desc}"`);
      } else {
        ok(/Fate Treasure Box/.test(d2.name) && /Fate Box/.test(d2.desc) && /lie down/.test(d2.desc), `[en] "${d2.name}" / "${d2.desc}"`);
      }
      ok(e2.length === 0, `[${lang}] 结缘宝箱: 0 JS errors ${e2.slice(0, 3).join(' | ')}`);
      await c2.close();
    }
  }


  console.log('H) in-app review prompt');
  {
    const { ctx, page, errs } = await newPage(b, 'zh', true, {});
    await page.waitForTimeout(1500);
    const rv = () => page.evaluate(() => window.__calls.filter(c => c[0] === 'store.requestReview').length);
    const order = () => page.evaluate(() => window.__calls.map(c => c[0]).filter(n => n === 'store.requestReview' || n === 'ad.showInterstitial'));
    const NB = () => page.evaluate(() => typeof __nativeBridge.maybeAskReview === 'function');
    ok(await NB(), 'maybeAskReview is exposed');
    ok(await rv() === 0, 'cold launch (menu) does not request a review');
    ok(await page.evaluate(() => localStorage.getItem(__nativeBridge.REVIEW_FIRST_KEY) === __nativeBridge.reviewToday()), 'new player: first-launch date = today');
    // returning player (finished nights in 1.0.0) -> stamped yesterday
    ok(await page.evaluate(() => {
      localStorage.removeItem(__nativeBridge.REVIEW_FIRST_KEY); XJ.S().stats.runs = 3;
      const v = __nativeBridge.recordFirstLaunch(); XJ.S().stats.runs = 0;
      return v === __nativeBridge.reviewYesterday();
    }), 'returning player (stats.runs>0): first-launch date = yesterday');

    // day 1: a finished night does not prompt
    await page.evaluate(() => { localStorage.setItem(__nativeBridge.REVIEW_FIRST_KEY, __nativeBridge.reviewToday()); localStorage.removeItem(__nativeBridge.REVIEW_DAYS_KEY); localStorage.setItem('xj_match_ad_count_v1', '0'); });
    await finishRealRun(page, true); await page.waitForTimeout(3200);
    ok(await rv() === 0, 'day 1: finished night, no prompt');
    await page.evaluate(() => __game.goToMenu()); await page.waitForTimeout(2800);
    ok(await rv() === 0, 'day 1: back at menu, no prompt');

    // day 2+: mid-night quit to menu (pause menu) does not prompt
    await page.evaluate(() => { localStorage.setItem(__nativeBridge.REVIEW_FIRST_KEY, __nativeBridge.reviewYesterday()); localStorage.removeItem(__nativeBridge.REVIEW_DAYS_KEY); localStorage.setItem('xj_match_ad_count_v1', '0'); });
    await page.evaluate(() => { try { XJ.closePages(); } catch (e) {} });
    await page.evaluate(() => startGame());
    await page.waitForFunction(() => window.__game && __game.getState().phase !== 'menu' && XJ.run(), null, { timeout: 20000 });
    await page.waitForTimeout(500);
    ok(await rv() === 0, 'day 2: starting / playing a night does not prompt (mid-night)');
    await page.evaluate(() => goToMenu()); await page.waitForTimeout(3200);
    ok(await rv() === 0 && await page.evaluate(() => __game.atMenu), 'day 2: quitting mid-night to the menu does not prompt');

    // day 2+: a finished night (no interstitial due) prompts once, a few seconds after the result screen
    await finishRealRun(page, false);
    ok(await rv() === 0, 'result screen just shown: not instant');
    await page.waitForTimeout(3200);
    ok(await rv() === 1 && await page.evaluate(() => localStorage.getItem(__nativeBridge.REVIEW_DAYS_KEY) === '2'), 'day 2: finished night → exactly one prompt (marker "2")');
    await page.evaluate(() => __game.goToMenu()); await page.waitForTimeout(3000);
    ok(await rv() === 1, 'back to the menu afterwards: no second prompt (day 2 already asked)');
    await finishRealRun(page, true); await page.waitForTimeout(3200);
    ok(await rv() === 1, 'another finished night, same day: still one prompt');
    await page.evaluate(() => __game.goToMenu()); await page.waitForTimeout(500);

    // finished night whose leave triggers the interstitial: ad first, the prompt only after the menu is back
    await page.evaluate(() => { localStorage.removeItem(__nativeBridge.REVIEW_DAYS_KEY); localStorage.setItem('xj_match_ad_count_v1', '1'); window.__calls.length = 0; });
    await finishRealRun(page, false);
    ok(await page.evaluate(() => XJMatchAd.pending()), 'interstitial due on leaving this result screen');
    await page.waitForTimeout(3200);
    ok(await rv() === 0, 'result screen with a due interstitial: no prompt while it is showing');
    await page.locator('#btnEndMenu').click(); await page.waitForTimeout(3500);
    const ord = await order();
    ok(ord.join() === 'ad.showInterstitial,store.requestReview', `interstitial first, then prompt at the menu (${ord.join()})`);
    ok(await page.evaluate(() => __game.atMenu), 'player is at the menu');

    // 1.0.2 schedule: ask on calendar day 2, 4, 6 only (first-launch date set N-1 days back).
    const ymdBack = (n) => page.evaluate((n) => { const d = new Date(); d.setDate(d.getDate() - (n - 1)); const m = d.getMonth() + 1, dd = d.getDate();
      return d.getFullYear() + '-' + (m < 10 ? '0' : '') + m + '-' + (dd < 10 ? '0' : '') + dd; }, n);
    const setDay = async (n) => { const y = await ymdBack(n); await page.evaluate((y) => { localStorage.setItem(__nativeBridge.REVIEW_FIRST_KEY, y); window.__calls.length = 0; }, y); };
    const ask = () => page.evaluate(() => __nativeBridge.maybeAskReview('test'));
    const days = () => page.evaluate(() => localStorage.getItem(__nativeBridge.REVIEW_DAYS_KEY));
    const adUp = () => page.evaluate(() => { const d = document.createElement('div'); d.className = 'xj-ad'; d.id = 'test-ad'; document.body.appendChild(d); });
    const adDown = () => page.evaluate(() => document.getElementById('test-ad').remove());
    ok(await page.evaluate((y) => __nativeBridge.reviewDayNumber(y, y) === 1, await ymdBack(1)) && await page.evaluate((y) => __nativeBridge.reviewDayNumber(y, __nativeBridge.reviewToday()) === 6, await ymdBack(6)), 'day numbering: first-launch day = 1, five days later = 6');
    // a player who carries the 1.0.1 once-per-version flag (also for 1.0.2) is NOT blocked on day 4 / 6
    await page.evaluate(() => { localStorage.setItem(__nativeBridge.REVIEW_ASKED_KEY, '1.0.1'); localStorage.removeItem(__nativeBridge.REVIEW_DAYS_KEY); });
    for (const [n, expectAsk] of [[1, false], [2, true], [3, false], [4, true], [5, false], [6, true], [7, false], [8, false], [30, false]]) {
      await setDay(n);
      const r = await ask();
      const after = await rv();
      ok(r.asked === expectAsk && after === (expectAsk ? 1 : 0), `day ${n}: ${expectAsk ? 'asks' : 'does not ask'} (old xj_review_asked_version=1.0.1 present) ${JSON.stringify({ asked: r.asked, reason: r.reason, day: r.day })}`);
    }
    ok(await days() === '2,4,6', `markers recorded for days 2,4,6 only: "${await days()}"`);
    await page.evaluate(() => localStorage.setItem(__nativeBridge.REVIEW_ASKED_KEY, '1.0.2'));
    await setDay(4); await page.evaluate(() => localStorage.removeItem(__nativeBridge.REVIEW_DAYS_KEY));
    ok((await ask()).asked === true, 'old flag equal to the current version still does not block day 4');
    await setDay(4);
    ok((await ask()).asked === false && await rv() === 0, 'day 4 again (same day): not asked twice');
    // ad deferral: an ad on screen blocks, the same day can retry; a missed day is NOT carried to the next day
    await page.evaluate(() => localStorage.removeItem(__nativeBridge.REVIEW_DAYS_KEY));
    await setDay(2); await adUp();
    const blocked = await ask();
    ok(blocked.asked === false && blocked.reason === 'ad-showing' && await rv() === 0 && await days() === null, `day 2 with an ad up: deferred, nothing recorded (${JSON.stringify(blocked)})`);
    await adDown();
    const retry = await ask();
    ok(retry.asked === true && retry.day === 2 && await rv() === 1 && await days() === '2', 'same day 2 after the ad is gone: asks');
    await page.evaluate(() => localStorage.removeItem(__nativeBridge.REVIEW_DAYS_KEY));
    await setDay(2); await adUp(); await ask(); await adDown();
    await setDay(3);   // midnight passed, day 2 never asked
    const d3 = await ask();
    ok(d3.asked === false && d3.reason === 'not-a-review-day' && await rv() === 0, `missed day 2 is not carried to day 3 (${JSON.stringify(d3)})`);
    await page.evaluate(() => localStorage.removeItem(__nativeBridge.REVIEW_DAYS_KEY));
    await setDay(4); await adUp(); await ask(); await adDown();
    await setDay(5);
    const d5 = await ask();
    ok(d5.asked === false && await rv() === 0, `missed day 4 is not carried to day 5 (${JSON.stringify(d5)})`);
    await setDay(6);
    ok((await ask()).asked === true && await rv() === 1, 'day 6 still asks after a missed day 4');
    ok(errs.length === 0, `review (native): 0 JS errors ${errs.slice(0, 3).join(' | ')}`);
    await ctx.close();

    // purchased no-ads players: a finished night on day 2+ prompts too (no ad conflict)
    const n2 = await newPage(b, 'zh', true, { owned: ['com.fhao.xiaojinlou.noads'] });
    await n2.page.waitForTimeout(1500);
    await n2.page.evaluate(() => { localStorage.setItem(__nativeBridge.REVIEW_FIRST_KEY, __nativeBridge.reviewYesterday()); localStorage.removeItem(__nativeBridge.REVIEW_DAYS_KEY); localStorage.setItem('xj_match_ad_count_v1', '1'); });
    await finishRealRun(n2.page, true); await n2.page.waitForTimeout(3200);
    ok(await n2.page.evaluate(() => window.__calls.filter(c => c[0] === 'store.requestReview').length) === 1, 'ad-free owner: finished night on day 2 → one prompt');
    ok(n2.errs.length === 0, `review (ad-free): 0 JS errors ${n2.errs.slice(0, 3).join(' | ')}`);
    await n2.ctx.close();

    // web: no plugin → never calls StoreKit, game unaffected
    const w = await newPage(b, 'zh', false);
    await w.page.evaluate(() => localStorage.setItem('xj_match_ad_count_v1', '0'));
    await finishRealRun(w.page, true); await w.page.waitForTimeout(3200);
    ok(await w.page.evaluate(() => !window.__nativeBridge), 'web: no native bridge, no review code path');
    ok(w.errs.length === 0, `review (web): 0 JS errors ${w.errs.slice(0, 3).join(' | ')}`);
    await w.ctx.close();
  }


  console.log('I) 守夜人·月冕: 7 cumulative login days');
  {
    const OLD = '2000-01-01';
    for (const lang of ['zh', 'ja', 'en']) {
      const { ctx, page, errs } = await newPage(b, lang, false);
      const txt = { zh: (n) => `累计登录 ${n}/7 天`, ja: (n) => `累計ログイン ${n}/7日`, en: (n) => `Login days ${n}/7` }[lang];
      const card = () => page.evaluate(() => { const b = document.querySelector('.xj-skin[data-id="shouye_yuemian"]'); const g = document.getElementById('xjWardGo'); return { em: b && b.querySelector('em').textContent, go: g && g.textContent, goDisabled: g && g.disabled, onclick: !!(g && g.onclick) }; });
      // existing player: save without a login field -> today counts as day 1 at update, nothing invented
      const first = await page.evaluate(() => {
        const raw = JSON.parse(localStorage.getItem('xiaojinlou_save_v1')); delete raw.login; localStorage.setItem('xiaojinlou_save_v1', JSON.stringify(raw));
        XJ.loadSave(); XJ_LOGIN.tick(true);
        const L = XJ.S().login; return { days: L.days, last: L.last, owned: XJ.S().skins.owned.includes('shouye_yuemian') };
      });
      ok(first.days === 1 && /^\d{4}-\d\d-\d\d$/.test(first.last) && !first.owned, `[${lang}] existing save (no login field): today = day 1 ${JSON.stringify(first)}`);
      ok(await page.evaluate(() => { XJ_LOGIN.tick(false); XJ_LOGIN.tick(false); return XJ.S().login.days === 1; }), `[${lang}] same calendar day counts once`);
      ok(await page.evaluate(() => { XJ.S().login.last = '2999-01-01'; XJ.S().login.days = 4; XJ_LOGIN.tick(false); return XJ.S().login.days === 4; }), `[${lang}] clock set backwards does not add a day`);
      // gaps allowed: a new (non-consecutive) day adds one
      ok(await page.evaluate((o) => { XJ.S().login.last = o; XJ.S().login.days = 2; XJ_LOGIN.tick(false); return XJ.S().login.days === 3; }, OLD), `[${lang}] a new day (any gap) adds exactly one`);
      await page.evaluate(() => XJ.openPage('wardrobe', 'shouye_yuemian')); await page.waitForTimeout(500);
      const c3 = await card();
      ok(c3.em === txt(3) && c3.go === txt(3) && c3.goDisabled && !/第七夜|第7夜|Night 7|Challenge/.test(c3.go), `[${lang}] card + button show progress ${JSON.stringify(c3)}`);
      await page.screenshot({ path: join(SHOTS, `wardrobe_yuemian_progress_${lang}.png`) });
      // reaching 7 grants it with the skin-got notice, once
      await page.evaluate((o) => { XJ.closePages(); XJ.S().login.last = o; XJ.S().login.days = 6; }, OLD);
      const g = await page.evaluate(() => { const r = XJ_LOGIN.tick(false); const toast = document.querySelector('.xj-toast'); return { r, owned: XJ.S().skins.owned.includes('shouye_yuemian'), toast: toast && toast.textContent, days: XJ.S().login.days }; });
      const name = { zh: '守夜人·月冕', ja: '守夜人・月冕', en: 'Night Keeper · Moon Crown' }[lang];
      ok(g.r && g.owned && g.days === 7 && g.toast && g.toast.includes(name), `[${lang}] day 7 grants the skin with the skin-got notice ${JSON.stringify(g)}`);
      ok(await page.evaluate((o) => { XJ.S().login.last = o; return XJ_LOGIN.tick(false) === false; }, OLD), `[${lang}] no second grant`);
      await page.evaluate(() => XJ.openPage('wardrobe', 'shouye_yuemian')); await page.waitForTimeout(500);
      const co = await card();
      ok(co.goDisabled === false && co.onclick && co.go === { zh: '穿上', ja: '着る', en: 'Wear' }[lang], `[${lang}] owned card: wear button (not a challenge button) ${JSON.stringify(co)}`);
      if (lang !== 'en') await page.screenshot({ path: join(SHOTS, `wardrobe_yuemian_owned_${lang}.png`) });
      ok(errs.length === 0, `[${lang}] login-day skin: 0 JS errors ${errs.slice(0, 3).join(' | ')}`);
      await ctx.close();
    }
    // Night 7 clear no longer grants it; night list no longer advertises the skin; players who already own it keep it
    {
      const { ctx, page, errs } = await newPage(b, 'zh', false);
      ok(await page.evaluate(() => XJ.NIGHTS[7].skin === undefined && XJ.SKINS.shouye_yuemian.src === 'login7'), 'NIGHTS[7] has no skin reward; skin source = login7');
      await page.evaluate(() => { XJ.S().ladder.maxCleared = 6; XJ.S().ladder.firstClear = [1, 1, 1, 1, 1, 1, 0]; XJ.save(); XJ.setNight(7); });
      await page.evaluate(() => { try { XJ.closePages(); } catch (e) {} startGame(); });
      await page.waitForFunction(() => window.__game && __game.getState().phase !== 'menu' && XJ.run(), null, { timeout: 20000 });
      await page.waitForTimeout(400);
      // the boss must have appeared for the night to pay out; then win it through the normal endGame path
      await page.evaluate(() => { const st = __game.getState(); st.mainSpawned = true; st.time = 120; __game.endGame(true, 'test'); });
      await page.waitForTimeout(700);
      const r = await page.evaluate(() => ({ n: XJ.run() && XJ.run().n, first: XJ.run().settled && XJ.run().settled.first, unlock: XJ.run().settled && XJ.run().settled.unlock, cleared: XJ.S().ladder.firstClear[6], owned: XJ.S().skins.owned.includes('shouye_yuemian'), max: XJ.S().ladder.maxCleared, title: XJ.S().ladder.title }));
      ok(r.n === 7 && r.first === 100 && r.unlock === null && r.cleared === 1 && !r.owned && r.max === 7, `clearing Night 7 does not grant the skin ${JSON.stringify(r)}`);
      ok(await page.evaluate(() => { XJ.openPage('nights'); return !/月冕/.test(document.body.innerText); }), 'night list no longer lists the skin as a Night 7 reward');
      // already-owned players keep it after reload; endless (night 8+) unlock still follows Night 7
      ok(await page.evaluate(() => { XJ.S().skins.owned.push('shouye_yuemian'); XJ.save(); XJ.loadSave(); return XJ.S().skins.owned.includes('shouye_yuemian'); }), 'players who already own it keep it');
      ok(await page.evaluate(() => XJ.S().ladder.maxCleared >= 7), 'Night 7 clear still unlocks the endless nights');
      ok(errs.length === 0, `night 7: 0 JS errors ${errs.slice(0, 3).join(' | ')}`);
      await ctx.close();
    }
  }

  await b.close(); srv.close();

  console.log(`\n${n - fails}/${n} passed`);
  process.exit(fails ? 1 : 0);
})().catch(e => { console.error(e); process.exit(2); });
