#!/usr/bin/env node
/**
 * Headless check of www/index.html (game + native-bridge.js):
 *  A) web fallback (no Capacitor): game boots, 0 errors, settings shows the new section in zh/ja/en
 *  B) simulated native (mock Capacitor plugins): AdMob rewarded/interstitial hooks, StoreKit purchase,
 *     Restore Purchases, Apple sign-in + Firestore cloud save, double-confirm Delete Account, price label
 * Usage: PW=/tmp/pw/node_modules/playwright node scripts/test-web.mjs   (screenshots -> test-shots/)
 */
import { createRequire } from 'node:module';
import { resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { mkdirSync } from 'node:fs';
const require = createRequire(import.meta.url);
const { chromium } = require(process.env.PW || 'playwright');
const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const URL = 'file://' + resolve(root, 'www/index.html');
const SHOTS = resolve(root, 'test-shots'); mkdirSync(SHOTS, { recursive: true });

let fails = 0, n = 0;
const ok = (c, m) => { n++; if (!c) { fails++; console.log('  FAIL', m); } else console.log('  ok  ', m); };
const PROF = { caps: { pick: 3, dyn: 2, map: 2 }, frags: { 0: [1, 1, 1, 1] }, shieldTier: 1, maxHp: 4, inv: { pick: 2, dyn: 1, map: 1, shield: 0, arrow: 0, amulet: 0 }, floor: 7, gold: 1260, runCount: 2 };
const TXT = {
  zh: { acc: '账号与云存档', apple: '通过 Apple 登录', restore: '恢复购买', del: '删除账号', privacy: '隐私政策' },
  ja: { acc: 'アカウントとクラウドセーブ', apple: 'Appleでサインイン', restore: '購入を復元', del: 'アカウントを削除', privacy: 'プライバシーポリシー' },
  en: { acc: 'Account & Cloud Save', apple: 'Sign in with Apple', restore: 'Restore Purchases', del: 'Delete Account', privacy: 'Privacy Policy' }
};

/* in-page mock of the four native plugins (runs before the game) */
function mockNative(opts) {
  const calls = []; window.__calls = calls;
  const listeners = {};
  const on = (plugin) => (ev, fn) => { (listeners[plugin + ':' + ev] = listeners[plugin + ':' + ev] || []).push(fn); return Promise.resolve({ remove() {} }); };
  const emit = (plugin, ev, d) => (listeners[plugin + ':' + ev] || []).forEach(f => f(d));
  const rec = (name, ret) => (o) => { calls.push(name); return typeof ret === 'function' ? ret(o) : Promise.resolve(ret); };
  let owned = !!opts.owned, user = null, doc = opts.cloudDoc || null;
  const U = { uid: 'uid-123', email: 'cat@example.com', displayName: 'Cat', providerId: 'firebase', providerData: [{ providerId: 'apple.com' }] };
  window.Capacitor = {
    isNativePlatform: () => true, getPlatform: () => 'ios',
    Plugins: {
      NativeStoreKit: {
        addListener: on('NativeStoreKit'),
        getProduct: rec('store.getProduct', { productId: 'com.fhao.meowtreasurehunt.noads', displayPrice: opts.price || '¥1,500' }),
        checkEntitlement: rec('store.checkEntitlement', () => Promise.resolve({ active: owned })),
        purchase: rec('store.purchase', (o) => { owned = o.productId === 'com.fhao.meowtreasurehunt.noads'; return Promise.resolve({ purchased: owned }); }),
        restore: rec('store.restore', () => Promise.resolve({ active: owned, synced: true })),
        getEnvironment: rec('store.getEnvironment', { environment: 'sandbox' })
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
      FirebaseAuthentication: {
        addListener: on('FirebaseAuthentication'),
        getCurrentUser: rec('auth.getCurrentUser', () => Promise.resolve({ user })),
        signInWithApple: rec('auth.signInWithApple', () => { user = U; return Promise.resolve({ user, credential: { providerId: 'apple.com', authorizationCode: 'code-xyz' } }); }),
        signInWithGoogle: rec('auth.signInWithGoogle', () => { user = Object.assign({}, U, { providerData: [{ providerId: 'google.com' }] }); return Promise.resolve({ user }); }),
        signOut: rec('auth.signOut', () => { user = null; return Promise.resolve(); }),
        revokeAccessToken: rec('auth.revokeAccessToken', (o) => { window.__revoked = o.token; return Promise.resolve(); }),
        deleteUser: rec('auth.deleteUser', () => { user = null; return Promise.resolve(); })
      },
      FirebaseFirestore: {
        addListener: on('FirebaseFirestore'),
        getDocument: rec('fs.getDocument', (o) => Promise.resolve({ snapshot: { id: 'uid-123', path: o.reference, data: doc } })),
        setDocument: rec('fs.setDocument', (o) => { window.__lastSet = o; doc = o.data; return Promise.resolve(); }),
        deleteDocument: rec('fs.deleteDocument', (o) => { window.__deleted = o.reference; doc = null; return Promise.resolve(); })
      }
    }
  };
}

(async () => {
  const b = await chromium.launch({ channel: process.env.PW_CHANNEL || 'chrome', args: ['--no-sandbox'] });
  const page = async (locale, init, lang) => {
    const c = await b.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, locale, isMobile: true, hasTouch: true });
    const p = await c.newPage(); p.errs = [];
    p.on('pageerror', e => p.errs.push('pageerror: ' + e));
    p.on('console', m => { if (m.type() === 'error') p.errs.push('console: ' + m.text()); });
    await p.addInitScript(([pr, l]) => { if (!localStorage.getItem('wb_test_init')) { localStorage.setItem('wb_test_init', '1'); localStorage.setItem('wabao_intro_seen', '1'); localStorage.setItem('wabao_tut_seen', '1'); localStorage.setItem('wabao_profile_v2', JSON.stringify(pr)); if (l) localStorage.setItem('wabao_lang', l); } }, [PROF, lang]);
    if (init) await p.addInitScript(init.fn, init.arg);
    await p.goto(URL); await p.waitForTimeout(1500);
    return p;
  };
  const openSettings = async (p) => { await p.click('#btnStartSettings'); await p.waitForTimeout(250); };
  const txt = (p, sel) => p.$eval(sel, e => e.textContent).catch(() => null);

  /* ---------- A) web fallback, zh / ja / en ---------- */
  for (const [l, loc] of [['zh', 'zh-CN'], ['ja', 'ja-JP'], ['en', 'en-US']]) {
    console.log(`\n[A] web fallback · ${l}`);
    const p = await page(loc, null, l);
    ok(await p.evaluate(() => window.NativeBridge && window.NativeBridge.native === false), 'bridge loaded, web mode');
    ok(await p.evaluate(() => document.getElementById('startScreen').classList.contains('show')), 'start screen shown');
    await openSettings(p);
    ok(await p.evaluate(() => document.getElementById('mSettings').classList.contains('show')), 'settings opens');
    ok(await p.$$eval('#setBody [data-act]', e => e.map(x => x.dataset.act).join(',')) === 'music,sfx,replay,save,clear,close', 'original settings rows intact');
    ok((await txt(p, '#nbAcc .sHd')) === TXT[l].acc, 'section header ' + TXT[l].acc);
    ok((await txt(p, '#nbAcc [data-nact="apple"] .lab')) === TXT[l].apple, 'Apple button text');
    ok(await p.$$eval('#nbAcc [data-nact="google"]', e => e.length) === 1, 'Google button');
    ok(((await txt(p, '#nbAcc [data-nact="restore"] .tt')) || '') === TXT[l].restore, 'Restore Purchases row');
    ok(await p.$$eval('#nbAcc a.nbLink', e => e.length) === 3, 'privacy / terms / support links');
    ok(((await txt(p, '#nbAcc a.nbLink .tt')) || '') === TXT[l].privacy, 'privacy link text');
    ok(await p.$$eval('#nbAcc [data-nact="delete"]', e => e.length) === 0, 'no delete row when signed out');
    ok(await p.evaluate(() => { const v = document.querySelector('#setBody p.ver'); const a = document.getElementById('nbAcc'); return !!(v && a && (a.compareDocumentPosition(v) & Node.DOCUMENT_POSITION_FOLLOWING)); }), 'section sits above version line');
    ok(await p.evaluate(() => { const w = document.querySelector('#mSettings .modal'); const r = w.getBoundingClientRect(); return r.width <= 390 && document.documentElement.scrollWidth <= 390; }), 'no horizontal overflow');
    await p.$eval('#nbAcc [data-nact="apple"]', e => e.click()); await p.waitForTimeout(100);
    ok(((await txt(p, '#nbMsg')) || '').length > 0, 'web: sign-in explains app-only');
    await p.screenshot({ path: `${SHOTS}/A_web_${l}_settings.png`, fullPage: false });
    await p.evaluate(() => { const s = document.querySelector('#mSettings .pzWell') || document.querySelector('#setBody'); s.scrollTop = 99999; });
    await p.waitForTimeout(100);
    await p.screenshot({ path: `${SHOTS}/A_web_${l}_settings_bottom.png` });
    ok(p.errs.length === 0, 'zero JS errors ' + (p.errs.join(' | ')));
    await p.context().close();
  }

  /* ---------- B) simulated native ---------- */
  console.log('\n[B] simulated native · zh');
  let p = await page('zh-CN', { fn: mockNative, arg: {} }, 'zh');
  await p.waitForTimeout(1500); // initAds runs after 1.2 s
  const calls = () => p.evaluate(() => window.__calls.slice());
  let c = await calls();
  ok(c.includes('store.checkEntitlement') && c.includes('store.getProduct'), 'startup: entitlement + product price');
  ok(['ad.consent', 'ad.attStatus', 'ad.attRequest', 'ad.initialize'].every(x => c.includes(x)), 'startup: UMP -> ATT -> AdMob.initialize');
  ok(c.includes('ad.prepareRewarded') && c.includes('ad.prepareInterstitial'), 'ads preloaded');
  ok(await p.evaluate(() => window.__lastAdOpts && window.__lastAdOpts.adId === 'ca-app-pub-4639269024657899/6482806307' && window.__lastAdOpts.isTesting === true), 'rewarded unit id + test ads in TestFlight(sandbox)');
  // rewarded (revive-style) & interstitial (run-end) through the game's own showAd()
  ok(await p.evaluate(() => new Promise(r => { showAd({ forced: false, head: 'x', close: 'y' }, () => r(true)); setTimeout(() => r(false), 3000); })), 'rewarded ad -> reward callback');
  ok(await p.evaluate(() => !document.getElementById('adFull').classList.contains('show')), 'simulated web ad overlay not used on native');
  ok(await p.evaluate(() => new Promise(r => { showAd({ forced: true }, () => r(true)); setTimeout(() => r(false), 3000); })), 'interstitial -> continue callback');
  c = await calls();
  ok(c.includes('ad.showRewarded') && c.includes('ad.showInterstitial'), 'AdMob show* called');

  // settings: sign in with Apple -> cloud upload
  await openSettings(p);
  ok(await p.$$eval('#nbAcc .lBtn.nbOn', e => e.length) === 2, 'Apple/Google buttons enabled');
  await p.click('#nbAcc [data-nact="apple"]'); await p.waitForTimeout(600);
  c = await calls();
  ok(c.includes('auth.signInWithApple') && c.includes('fs.getDocument') && c.includes('fs.setDocument'), 'Apple sign-in -> no cloud doc -> upload');
  ok(await p.evaluate(() => window.__lastSet && window.__lastSet.reference === 'users/uid-123' && typeof window.__lastSet.data.ls.wabao_profile_v2 === 'string'), 'Firestore users/{uid} with profile');
  ok(await p.$$eval('#nbAcc [data-nact]', e => e.map(x => x.dataset.nact).join(',')) === 'upload,download,signout,restore,delete', 'signed-in rows');
  await p.screenshot({ path: `${SHOTS}/B_native_zh_signed_in.png` });
  for (const [l] of [['ja'], ['en']]) {
    await p.click(`#setBody .seg button[data-lang="${l}"]`); await p.waitForTimeout(300);
    ok((await txt(p, '#nbAcc [data-nact="delete"] .tt')) === TXT[l].del, `live language switch -> ${l}`);
    await p.screenshot({ path: `${SHOTS}/B_native_${l}_signed_in.png` });
  }
  await p.click('#setBody .seg button[data-lang="zh"]'); await p.waitForTimeout(300);

  // restore purchases (nothing owned yet)
  await p.click('#nbAcc [data-nact="restore"]'); await p.waitForTimeout(300);
  ok(/没有找到/.test(await txt(p, '#nbMsg') || ''), 'restore: none found message');

  // purchase via the game's shop button
  await p.click('#setBody [data-act="close"]'); await p.waitForTimeout(150);
  await p.evaluate(() => openShopFromTitle()); await p.waitForTimeout(400);
  ok(/¥1500/.test(await txt(p, '.shopIap .buyBtn') || ''), 'JP price label unchanged (¥1,500 == ¥1500)');
  await p.click('.shopIap .buyBtn'); await p.waitForTimeout(400);
  c = await calls();
  ok(c.includes('store.purchase'), 'shop button -> StoreKit purchase');
  ok(await p.evaluate(() => P.noAds === true && !!P.noAdsSince), 'P.noAds granted');
  ok(await p.$eval('.shopIap .buyBtn', e => e.disabled), 'shop shows owned');
  ok(await p.evaluate(() => new Promise(r => { const before = window.__calls.length; showAd({ forced: true }, () => r(window.__calls.length === before)); })), 'no ads after purchase');
  await p.screenshot({ path: `${SHOTS}/B_native_zh_shop_owned.png` });
  await p.keyboard.press('Escape').catch(() => {});
  await p.evaluate(() => { document.querySelectorAll('.modalBk.show').forEach(m => m.classList.remove('show')); });

  // delete account (double confirm + re-auth + revoke + delete doc + delete user)
  await p.evaluate(() => openSettings()); await p.waitForTimeout(200);
  await p.click('#nbAcc [data-nact="delete"]'); await p.waitForTimeout(200);
  ok(await p.evaluate(() => document.getElementById('mConfirm').classList.contains('show')), 'delete: first confirm');
  await p.screenshot({ path: `${SHOTS}/B_native_zh_delete_confirm1.png` });
  await p.click('#btnCfYes'); await p.waitForTimeout(200);
  ok(await p.evaluate(() => document.getElementById('mConfirm').classList.contains('show')), 'delete: second confirm');
  await p.screenshot({ path: `${SHOTS}/B_native_zh_delete_confirm2.png` });
  await p.click('#btnCfYes'); await p.waitForTimeout(600);
  c = await calls();
  ok(c.filter(x => x === 'auth.signInWithApple').length === 2, 'delete: re-authenticated with Apple');
  ok(await p.evaluate(() => window.__revoked === 'code-xyz' && window.__deleted === 'users/uid-123'), 'delete: Apple token revoked + Firestore doc deleted');
  ok(c.includes('auth.deleteUser'), 'delete: Firebase Auth user deleted');
  ok(await p.$$eval('#nbAcc [data-nact="apple"]', e => e.length) === 1, 'back to signed-out state');
  ok(/已删除/.test(await txt(p, '#nbMsg') || ''), 'delete: done message');
  ok(await p.evaluate(() => P.noAds === true), 'local progress + purchase kept');
  ok(p.errs.length === 0, 'zero JS errors ' + p.errs.join(' | '));
  await p.context().close();

  /* ---------- C) owned at launch, other storefront price, cloud doc found ---------- */
  console.log('\n[C] simulated native · en · owned + USD price + existing cloud save');
  const cloudDoc = { schema: 1, updatedAt: Date.now() - 3600e3, floor: 12, gold: 5000, ls: { wabao_profile_v2: JSON.stringify(Object.assign({}, PROF, { floor: 12, gold: 5000 })) } };
  p = await page('en-US', { fn: mockNative, arg: { owned: true, price: '$9.99', cloudDoc } }, 'en');
  ok(await p.evaluate(() => P.noAds === true), 'entitlement at launch -> noAds');
  ok(!(await p.evaluate(() => window.__calls.includes('ad.initialize'))), 'owner: AdMob/ATT never started');
  await p.evaluate(() => openShopFromTitle()); await p.waitForTimeout(300);
  await p.evaluate(() => { document.querySelectorAll('.modalBk.show').forEach(m => m.classList.remove('show')); P.noAds = false; renderShop(); showModal('mShop'); }); await p.waitForTimeout(200);
  ok(/\$9\.99/.test(await txt(p, '.shopIap .buyBtn') || ''), 'non-JP storefront shows App Store price ($9.99)');
  await p.evaluate(() => { P.noAds = true; document.querySelectorAll('.modalBk.show').forEach(m => m.classList.remove('show')); });
  await openSettings(p);
  await p.click('#nbAcc [data-nact="apple"]'); await p.waitForTimeout(500);
  ok(await p.evaluate(() => document.getElementById('mConfirm').classList.contains('show') && /Floor 12/.test(document.getElementById('cfTxt').textContent)), 'cloud save found -> offered');
  await p.screenshot({ path: `${SHOTS}/C_native_en_cloud_found.png` });
  await Promise.all([p.waitForNavigation({ waitUntil: 'load', timeout: 20000 }), p.click('#btnCfYes')]); await p.waitForTimeout(1500);
  const st = await p.evaluate(() => ({ f: P.floor, g: P.gold, na: P.noAds, url: location.href, ls: (localStorage.getItem('wabao_profile_v2') || '').slice(0, 120) }));
  ok(st.f === 12 && st.na === true, 'cloud restored after reload (floor 12), purchase kept ' + JSON.stringify(st));
  ok(p.errs.length === 0, 'zero JS errors ' + p.errs.join(' | '));
  await p.context().close();

  await b.close();
  console.log(`\n${n - fails}/${n} checks passed`);
  process.exit(fails ? 1 : 0);
})().catch(e => { console.error(e); process.exit(1); });
