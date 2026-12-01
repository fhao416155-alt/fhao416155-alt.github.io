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
const LSHOTS = resolve(root, 'shots'); mkdirSync(LSHOTS, { recursive: true });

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
        getProduct: rec('store.getProduct', () => new Promise(r => setTimeout(() => r({ productId: 'com.fhao.meowtreasurehunt.noads', displayPrice: opts.price || '¥1,500' }), opts.priceDelay || 0))),
        checkEntitlement: rec('store.checkEntitlement', () => Promise.resolve({ active: owned })),
        purchase: rec('store.purchase', (o) => { owned = o.productId === 'com.fhao.meowtreasurehunt.noads'; return Promise.resolve({ purchased: owned }); }),
        restore: rec('store.restore', () => Promise.resolve({ active: owned, synced: true })),
        getEnvironment: rec('store.getEnvironment', { environment: 'sandbox' }),
        requestReview: rec('store.requestReview', { requested: true }),
        getAppVersion: rec('store.getAppVersion', { version: opts.appVersion || '1.0.1', build: opts.appBuild || '108' })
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
        signInWithApple: rec('auth.signInWithApple', () => { if (opts.authErr) return Promise.reject(opts.authErr === 'cancel' ? { code: '1001', message: 'The operation couldn\u2019t be completed. canceled' } : { message: 'network down' }); user = U; return Promise.resolve({ user, credential: { providerId: 'apple.com', authorizationCode: 'code-xyz' } }); }),
        signInWithGoogle: rec('auth.signInWithGoogle', () => { if (opts.authErr) return Promise.reject({ message: 'network down' }); user = Object.assign({}, U, { providerData: [{ providerId: 'google.com' }] }); return Promise.resolve({ user }); }),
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
  let p;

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
  p = await page('zh-CN', { fn: mockNative, arg: {} }, 'zh');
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
  ok(/¥1,500/.test(await txt(p, '.shopIap .buyBtn') || ''), 'JP price label = StoreKit displayPrice (¥1,500)');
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

  /* ---------- D) first-launch account popup (simulated native), zh / ja / en ---------- */
  const LOGIN_TXT = {
    zh: { t: '账号登录', apple: '通过 Apple 登录', google: '通过 Google 登录', guest: '游客直接玩' },
    ja: { t: 'ログイン', apple: 'Appleでサインイン', google: 'Googleでサインイン', guest: 'ゲストであそぶ' },
    en: { t: 'Sign In', apple: 'Sign in with Apple', google: 'Sign in with Google', guest: 'Play as Guest' }
  };
  let ps;
  const popupState = (p) => p.evaluate(() => ({ shown: document.getElementById('nbLogin') && document.getElementById('nbLogin').classList.contains('show'),
    start: document.getElementById('startScreen').classList.contains('show'), login: localStorage.getItem('wabao_login'),
    inputs: document.querySelectorAll('#nbLogin input').length }));
  for (const [l, loc] of [['zh', 'zh-CN'], ['ja', 'ja-JP'], ['en', 'en-US']]) {
    console.log(`\n[D] native first-launch account popup · ${l}`);
    const T_ = LOGIN_TXT[l];
    let p = await page(loc, { fn: mockNative, arg: {} }, l);
    ok((await popupState(p)).login === null, 'fresh install: no wabao_login yet');
    await p.click('#btnStartPlay'); await p.waitForTimeout(400);
    ps = await popupState(p);
    ok(ps.shown && ps.start, 'tap Start -> account popup, game not started yet');
    ok(ps.inputs === 0, 'no account/password input fields');
    ok((await txt(p, '#nbLoginT')) === T_.t, 'title localized: ' + T_.t);
    const labs = await p.$$eval('#nbLoginBody [data-nlogin]', e => e.map(x => x.dataset.nlogin + ':' + x.textContent.trim()));
    ok(labs.join('|') === `apple:${T_.apple}|google:${T_.google}|guest:${T_.guest}`, 'Apple first, then Google, then Guest: ' + labs.join('|'));
    const box = await p.$$eval('#nbLoginBody .lBtn', e => e.map(x => { const r = x.getBoundingClientRect(); return [r.width, r.height, r.top]; }));
    ok(box[0][0] === box[1][0] && box[0][1] === box[1][1] && box[0][2] < box[1][2], 'Apple button same size as Google and above it');
    await p.screenshot({ path: `${LSHOTS}/login_popup_${l}.png` });
    await p.click('[data-nlogin="apple"]'); await p.waitForTimeout(900);
    ps = await popupState(p);
    ok(!ps.shown && !ps.start && ps.login === 'apple', 'Apple sign-in -> popup gone, wabao_login=apple, game started');
    ok(await p.evaluate(() => window.NativeBridge.user && window.NativeBridge.user.uid === 'uid-123'), 'signed in (Firebase user set)');
    ok(await p.evaluate(() => window.__calls.includes('fs.setDocument')), 'cloud save uploaded after sign-in (no cloud doc yet)');
    ok(p.errs.length === 0, 'zero JS errors ' + p.errs.join(' | '));
    await p.context().close();
  }

  console.log('\n[D2] popup: guest, cancel, failure, remembered, cloud save offered');
  p = await page('zh-CN', { fn: mockNative, arg: { authErr: 'cancel' } }, 'zh');
  await p.click('#btnStartPlay'); await p.waitForTimeout(300);
  await p.click('[data-nlogin="apple"]'); await p.waitForTimeout(600);
  ps = await popupState(p);
  ok(ps.shown && ps.start && ps.login === null, 'cancelled Apple sign-in: popup stays, nothing saved');
  ok(/已取消登录/.test(await txt(p, '#nbToast')) && await p.evaluate(() => document.getElementById('nbToast').classList.contains('show')), 'cancel -> toast');
  await p.click('[data-nlogin="google"]'); await p.waitForTimeout(600);
  ps = await popupState(p);
  ok(ps.shown && ps.login === null && /登录失败/.test(await txt(p, '#nbToast')), 'failed Google sign-in: popup stays + failure toast');
  await p.screenshot({ path: `${SHOTS}/D_popup_fail_toast.png` });
  await p.context().close();

  p = await page('en-US', { fn: mockNative, arg: { authErr: 'fail' } }, 'en');
  await p.click('#btnStartPlay'); await p.waitForTimeout(300);
  await p.click('[data-nlogin="guest"]'); await p.waitForTimeout(500);
  ps = await popupState(p);
  ok(!ps.shown && !ps.start && ps.login === 'guest', 'guest works with sign-in broken/offline: game starts, wabao_login=guest');
  ok(!(await p.evaluate(() => window.__calls.some(c => c.startsWith('auth.signIn')))), 'guest makes no sign-in call');
  ok(p.errs.length === 0, 'zero JS errors ' + p.errs.join(' | '));
  // remembered: back on the title, Start goes straight in
  await p.evaluate(() => { showStartScreen(); });
  await p.click('#btnStartPlay'); await p.waitForTimeout(300);
  ps = await popupState(p);
  ok(!ps.shown && !ps.start, 'second Start tap: no popup (remembered)');
  await p.context().close();

  const cloudDocD = { schema: 1, updatedAt: Date.now() + 5000, floor: 12, gold: 5000, ls: { wabao_profile_v2: JSON.stringify(Object.assign({}, PROF, { floor: 12, gold: 5000 })) } };
  p = await page('en-US', { fn: mockNative, arg: { cloudDoc: cloudDocD } }, 'en');
  await p.click('#btnStartPlay'); await p.waitForTimeout(300);
  await p.click('[data-nlogin="google"]'); await p.waitForTimeout(900);
  ps = await popupState(p);
  ok(!ps.shown && ps.start && ps.login === 'google', 'Google sign-in with a newer cloud save: popup closes, cloud save offered first');
  ok(await p.evaluate(() => document.getElementById('mConfirm').classList.contains('show') && /Floor 12/.test(document.getElementById('cfTxt').textContent)), 'cloud-save confirm shown');
  await p.click('#btnCfNo'); await p.waitForTimeout(200);
  await p.click('#btnStartPlay'); await p.waitForTimeout(400);
  ps = await popupState(p);
  ok(!ps.shown && !ps.start, 'keep local -> Start now enters the game without the popup');
  ok(p.errs.length === 0, 'zero JS errors ' + p.errs.join(' | '));
  await p.context().close();

  p = await page('en-US', null, 'en');
  await p.click('#btnStartPlay'); await p.waitForTimeout(400);
  ok(!(await p.evaluate(() => !!document.getElementById('nbLogin'))) && !(await p.evaluate(() => document.getElementById('startScreen').classList.contains('show'))), 'web (non-native) build: no popup, game behaves as before');
  await p.context().close();

  /* ---------- E) no-ads price = StoreKit displayPrice, all languages and all price formats ---------- */
  console.log('\n[E] no-ads price follows StoreKit displayPrice');
  for (const price of ['¥68.00', '¥1,500', '$9.99', 'US$9.99', '￥1,500', '€9,99']) {
    for (const [l, loc] of [['zh', 'zh-CN'], ['ja', 'ja-JP'], ['en', 'en-US']]) {
      p = await page(loc, { fn: mockNative, arg: { price } }, l);
      await p.evaluate(() => { P.noAds = false; openShopFromTitle(); }); await p.waitForTimeout(300);
      const btn = await txt(p, '.shopIap .buyBtn') || '';
      const conf = await p.evaluate(() => T('shop.noAdsConfirm'));
      const bad = /1,?500|9\.99|¥|\$/.test(btn.replace(price, '')) || /1,?500|9\.99|¥|\$/.test(conf.replace(price, ''));
      ok(btn.includes(price) && conf.includes(price) && !bad, `${l} ${price}: button "${btn.trim()}" + confirm text`);
      if (l === 'zh' && price === '¥68.00') await p.screenshot({ path: `${SHOTS}/E_shop_price_cny.png` });
      ok(p.errs.length === 0, 'zero JS errors ' + p.errs.join(' | '));
      await p.context().close();
    }
  }
  p = await page('zh-CN', { fn: mockNative, arg: { price: '¥68.00', priceDelay: 5000 } }, 'zh');
  await p.evaluate(() => { P.noAds = false; openShopFromTitle(); });
  ok(/¥1500/.test(await txt(p, '.shopIap .buyBtn') || ''), 'before StoreKit answers: default price kept (¥1500)');
  await p.waitForTimeout(4500);
  ok(/¥68\.00/.test(await txt(p, '.shopIap .buyBtn') || ''), 'shop open while price loads -> button updates to ¥68.00');
  await p.context().close();


  /* ---------- F) 敲敲小老鼠 kitten rule + help text ---------- */
  console.log('\n[F] whack kitten rule and help text');
  const openWhack = async (p) => {
    await p.evaluate(() => {
      try { if (typeof DBG === 'object') DBG.nocd = true; } catch (e) {}
      const start = document.getElementById('startScreen');
      if (start && start.classList.contains('show') && typeof hideStartScreen === 'function') hideStartScreen();
      if (typeof startFloor === 'function') startFloor((typeof P !== 'undefined' && P.floor) || 1);
    });
    // startFloor assigns S inside a 30ms timeout
    await p.waitForTimeout(200);
    return p.evaluate(() => {
      if (typeof startPuzzle !== 'function') return { ok: false, reason: 'no startPuzzle' };
      startPuzzle('whack');
      const body = document.getElementById('pzBody');
      const count = document.getElementById('pzCount');
      if (count) count.remove();
      if (body) body.classList.remove('counting');
      if (typeof pzClearTimer === 'function') pzClearTimer();
      if (typeof PZ !== 'undefined' && PZ) {
        PZ.counting = false;
        PZ.paused = false;
        const modal = document.getElementById('mPuzzle');
        if (modal) modal.classList.remove('pzPaused');
      }
      return { ok: document.querySelectorAll('.whackHole').length === 9, holes: document.querySelectorAll('.whackHole').length, type: PZ && PZ.type };
    });
  };
  const HINT = {
    zh: { ph: /小心别敲到小猫/, hp: /小心别敲到小猫/ },
    ja: { ph: /子猫/, hp: /子猫/ },
    en: { ph: /kitten/i, hp: /kitten/i }
  };

  p = await page('zh-CN', null, 'zh');
  ok(await p.evaluate(() => !!(window.NativeBridge && typeof NativeBridge.whackDecideKitten === 'function')), 'NativeBridge.whackDecideKitten exposed');
  const freq = await p.evaluate(() => {
    const decide = NativeBridge.whackDecideKitten;
    const N = 8000;
    let indep = 0;
    for (let i = 0; i < N; i++) {
      if (decide({ need: 8, hits: 0, upMs: 1200, gapMs: 250, timeLeft: 20, wasKitten: false })) indep++;
    }
    let seqK = 0, repeats = 0, prev = false;
    for (let i = 0; i < 6000; i++) {
      const isK = decide({ need: 8, hits: 0, upMs: 1200, gapMs: 250, timeLeft: 20, wasKitten: prev });
      if (isK && prev) repeats++;
      if (isK) seqK++;
      prev = isK;
    }
    let tight = 0;
    for (let i = 0; i < 400; i++) {
      if (decide({ need: 8, hits: 6, upMs: 1200, gapMs: 250, timeLeft: 2, wasKitten: false })) tight++;
    }
    return { indep: indep / N, seq: seqK / 6000, repeats, tight };
  });
  ok(freq.indep >= 0.15 && freq.indep <= 0.25, `independent kitten rate ${freq.indep.toFixed(3)} is ~20%`);
  ok(freq.repeats === 0, `no two kittens in a row (repeats=${freq.repeats})`);
  ok(freq.seq >= 0.12 && freq.seq <= 0.22, `sequential rate ${freq.seq.toFixed(3)} stays near 1/6 with the no-repeat rule`);
  ok(freq.tight === 0, `tight remaining time never spawns a kitten (got ${freq.tight})`);

  for (const [l, loc] of [['zh', 'zh-CN'], ['ja', 'ja-JP'], ['en', 'en-US']]) {
    if (p) { await p.context().close(); p = null; }
    p = await page(loc, null, l);
    await p.evaluate((lang) => { if (typeof setLang === 'function') setLang(lang); }, l);
    const texts = await p.evaluate(() => ({ ph: T('ph.whack'), hp: T('hp.whack'), hint: (typeof PZ_HINT !== 'undefined' && PZ_HINT.whack) || '' }));
    ok(HINT[l].ph.test(texts.ph) && HINT[l].ph.test(texts.hint), `${l} ph.whack / PZ_HINT mention the kitten`);
    ok(HINT[l].hp.test(texts.hp) && texts.hp.split('|').length >= 5, `${l} hp.whack has a kitten step`);
    const opened = await openWhack(p);
    ok(opened.ok, `${l} startPuzzle('whack') -> 9 holes (${JSON.stringify(opened)})`);
    const hintUi = (await txt(p, '#pzHint')) || '';
    ok(HINT[l].ph.test(hintUi), `${l} #pzHint shows the new warning`);
    const help = await p.evaluate(() => {
      if (typeof openPzHelp === 'function') openPzHelp();
      const steps = [...document.querySelectorAll('#pzHelpSteps li')].map(li => li.textContent);
      if (typeof closePzHelp === 'function') closePzHelp();
      return steps;
    });
    ok(help.some(s => HINT[l].hp.test(s)), `${l} help card lists the kitten warning`);
    ok(p.errs.length === 0, `${l} help/open: zero JS errors ` + p.errs.join(' | '));
    await p.context().close();
    p = null;
  }

  p = await page('zh-CN', null, 'zh');
  ok((await openWhack(p)).ok, 'reopen whack for tap/ignore tests');
  await p.evaluate(() => {
    const orig = NativeBridge.whackDecideKitten;
    NativeBridge.whackDecideKitten = () => true;
    window.__restoreDecide = () => { NativeBridge.whackDecideKitten = orig; };
    if (typeof pzClearTimer === 'function') pzClearTimer();
    PZ.counting = false;
    const puz = PZ.puzzle;
    window.__whackSnap = { hits: puz.hits, misses: puz.misses };
    whackNext(0);
  });
  await p.waitForTimeout(120);
  const popped = await p.evaluate(() => !!document.querySelector('.whackHole.kitten.up'));
  ok(popped, 'forced decide -> a kitten popped up');
  await p.waitForTimeout(1300);
  const ign = await p.evaluate(() => {
    if (window.__restoreDecide) window.__restoreDecide();
    const puz = PZ && PZ.puzzle;
    return {
      hits: puz && puz.hits,
      misses: puz && puz.misses,
      snap: window.__whackSnap,
      stillOpen: !!(PZ && !PZ.closed && document.getElementById('mPuzzle') && document.getElementById('mPuzzle').classList.contains('show')),
      failed: !!(document.getElementById('mPzFail') && document.getElementById('mPzFail').classList.contains('show'))
    };
  });
  ok(ign.stillOpen && !ign.failed && ign.hits === ign.snap.hits && ign.misses === ign.snap.misses,
    `ignoring a kitten is not a hit or a miss (hits ${ign.hits}/${ign.snap.hits}, misses ${ign.misses}/${ign.snap.misses}, open=${ign.stillOpen}, fail=${ign.failed})`);

  await p.evaluate(() => {
    if (typeof pzClearTimer === 'function') pzClearTimer();
    if (!PZ || PZ.closed) startPuzzle('whack');
    const count = document.getElementById('pzCount'); if (count) count.remove();
    const body = document.getElementById('pzBody'); if (body) body.classList.remove('counting');
    if (PZ) { PZ.counting = false; PZ.paused = false; }
    if (typeof pzClearTimer === 'function') pzClearTimer();
    const puz = PZ.puzzle;
    puz.up = 4; puz.isKitten = true; puz.wasKitten = true; puz.upToken = (puz.upToken || 0) + 1;
    puz.hits = 2; puz.misses = 1;
    paintWhack();
  });
  await p.waitForTimeout(200);
  ok(await p.evaluate(() => document.querySelectorAll('.whackHole')[4].classList.contains('kitten')), 'center hole shows the kitten');
  await p.evaluate(() => {
    const el = document.querySelectorAll('.whackHole')[4];
    el.dispatchEvent(new PointerEvent('pointerdown', { bubbles: true, cancelable: true }));
  });
  await p.waitForTimeout(200);
  ok(await p.evaluate(() => document.querySelectorAll('.whackHole')[4].classList.contains('hit')), 'kitten hit face shown before fail');
  await p.waitForTimeout(500);
  const fail = await p.evaluate(() => ({
    failShown: !!(document.getElementById('mPzFail') && document.getElementById('mPzFail').classList.contains('show')),
    closed: !PZ || PZ.closed
  }));
  ok(fail.failShown && fail.closed, `tapping the kitten triggers pzLose / trap (failShown=${fail.failShown}, closed=${fail.closed})`);
  ok(p.errs.length === 0, 'kitten tap/ignore: zero JS errors ' + p.errs.join(' | '));
  await p.context().close();

  /* ---------- G) interstitial every 2 finished runs, including deaths ---------- */
  console.log('\n[G] interstitial every 2 finished runs');
  p = await page('zh-CN', { fn: mockNative, arg: {} }, 'zh');
  await p.waitForTimeout(400);
  const due = await p.evaluate(() => [0, 1, 2, 3, 4, 5, 6].map(n => ({ n, due: forcedAdDue(n) })));
  ok(due.every(x => x.due === (x.n > 0 && x.n % 2 === 0)), `forcedAdDue every 2 runs: ${JSON.stringify(due)}`);

  const runLog = await p.evaluate(() => {
    const log = [];
    const orig = showAd;
    showAd = function (opt, cb) { log.push({ forced: !!(opt && opt.forced), noAds: !!(typeof P !== 'undefined' && P.noAds) }); if (cb) cb(); };
    const out = {};
    P.noAds = false;
    P.runCount = 0;
    endRun(() => {});
    out.after1 = { runCount: P.runCount, ads: log.length };
    endRun(() => {});
    out.after2 = { runCount: P.runCount, ads: log.slice(), last: log[log.length - 1] };
    endRun(() => {});
    out.after3 = { runCount: P.runCount, ads: log.length };
    endRun(() => {});
    out.after4 = { runCount: P.runCount, ads: log.length };
    showAd = orig;
    window.__adLog = log;
    window.__adRunOut = out;
    return out;
  });
  // finishDeath needs a live floor (startFloor assigns S after 30ms)
  await p.evaluate(() => {
    if (typeof hideStartScreen === 'function' && document.getElementById('startScreen') && document.getElementById('startScreen').classList.contains('show')) hideStartScreen();
    if (typeof startFloor === 'function') startFloor((typeof P !== 'undefined' && P.floor) || 1);
  });
  await p.waitForTimeout(250);
  const deathLog = await p.evaluate(() => {
    const log = [];
    const orig = showAd;
    showAd = function (opt, cb) { log.push({ forced: !!(opt && opt.forced), noAds: !!(typeof P !== 'undefined' && P.noAds) }); if (cb) cb(); };
    P.noAds = false;
    P.runCount = 1;
    S.dead = true; S.over = false; S.amulet = false; S.revived = true;
    S.floorGold = 20; S.startGold = P.gold; S.startInv = Object.assign({}, P.inv);
    S.gold = P.gold; S.f = P.floor || 3;
    finishDeath();
    const death = { runCount: P.runCount, ads: log.slice() };
    log.length = 0;
    P.noAds = true;
    P.runCount = 1;
    let continued = false;
    endRun(() => { continued = true; });
    const noAds = { runCount: P.runCount, ads: log.slice(), continued };
    showAd = orig;
    return { death, noAds };
  });
  runLog.death = deathLog.death;
  runLog.noAds = deathLog.noAds;
  ok(runLog.after1.runCount === 1 && runLog.after1.ads === 0, `1st finished run: no interstitial (runCount=${runLog.after1.runCount}, ads=${runLog.after1.ads})`);
  ok(runLog.after2.runCount === 2 && runLog.after2.ads.length === 1 && runLog.after2.last.forced, `2nd finished run: interstitial (runCount=${runLog.after2.runCount})`);
  ok(runLog.after3.runCount === 3 && runLog.after3.ads === 1, `3rd finished run: no new interstitial (ads=${runLog.after3.ads})`);
  ok(runLog.after4.runCount === 4 && runLog.after4.ads === 2, `4th finished run: interstitial again (ads=${runLog.after4.ads})`);
  ok(runLog.death.runCount === 2 && runLog.death.ads.length === 1 && runLog.death.ads[0].forced, `finishDeath increments runCount and can fire the interstitial (runCount=${runLog.death.runCount}, ads=${JSON.stringify(runLog.death.ads)})`);
  ok(runLog.noAds.runCount === 2 && runLog.noAds.ads.length === 1 && runLog.noAds.ads[0].noAds && runLog.noAds.continued, 'no-ads owner: endRun still continues, showAd sees noAds');
  ok(await p.evaluate(() => {
    P.noAds = true;
    showAd({ forced: true }, () => {});
    const el = document.getElementById('adFull');
    return !el || !el.classList.contains('show');
  }), 'no-ads: real showAd does not show an overlay');
  ok(p.errs.length === 0, 'ad frequency: zero JS errors ' + p.errs.join(' | '));
  await p.context().close();

  /* ---------- H) App Store rating prompt (day 2+, once per version) ---------- */
  console.log('\n[H] in-app review prompt · day 2+ after a finished run');
  p = await page('zh-CN', { fn: mockNative, arg: {} }, 'zh');
  await p.waitForTimeout(400);
  const reviewCount = () => p.evaluate(() => (window.__calls || []).filter(x => x === 'store.requestReview').length);
  ok(await p.evaluate(() => !!(window.NativeBridge && typeof NativeBridge.maybeAskReview === 'function')), 'maybeAskReview is exposed');
  ok(await reviewCount() === 0, 'cold launch / first title screen does not request a review');
  ok(await p.evaluate(() => {
    const first = localStorage.getItem(NativeBridge.REVIEW_FIRST_KEY);
    // test profile already has runCount>0, so a returning player is stamped yesterday
    return first === NativeBridge.reviewYesterday();
  }), 'returning player: first-launch date stamped as yesterday');

  // First calendar day: do not prompt
  const day1 = await p.evaluate(() => {
    localStorage.setItem(NativeBridge.REVIEW_FIRST_KEY, NativeBridge.reviewToday());
    localStorage.removeItem(NativeBridge.REVIEW_ASKED_KEY);
    const before = (window.__calls || []).filter(x => x === 'store.requestReview').length;
    return NativeBridge.maybeAskReview('test-day1').then(r => ({
      r, after: (window.__calls || []).filter(x => x === 'store.requestReview').length, before
    }));
  });
  ok(day1.r && day1.r.asked === false && day1.r.reason === 'too-soon' && day1.after === day1.before, `day 1: no prompt (${JSON.stringify(day1.r)})`);

  // Day 2+ via maybeAskReview: prompt once
  const day2 = await p.evaluate(() => {
    localStorage.setItem(NativeBridge.REVIEW_FIRST_KEY, NativeBridge.reviewYesterday());
    localStorage.removeItem(NativeBridge.REVIEW_ASKED_KEY);
    const before = (window.__calls || []).filter(x => x === 'store.requestReview').length;
    return NativeBridge.maybeAskReview('test-day2').then(r => ({
      r, after: (window.__calls || []).filter(x => x === 'store.requestReview').length, before,
      askedVer: localStorage.getItem(NativeBridge.REVIEW_ASKED_KEY)
    }));
  });
  ok(day2.r && day2.r.asked === true && day2.after === day2.before + 1 && day2.askedVer === '1.0.1', `day 2+: prompts once (${JSON.stringify(day2.r)})`);

  const day2again = await p.evaluate(() => NativeBridge.maybeAskReview('test-day2-again').then(r => ({
    r, count: (window.__calls || []).filter(x => x === 'store.requestReview').length
  })));
  ok(day2again.r && day2again.r.asked === false && day2again.r.reason === 'already' && day2again.count === day2.after, 'same version: no second prompt');

  // New marketing version may ask again
  const newVer = await p.evaluate(() => {
    // simulate a version bump while keeping the already-asked flag from 1.0.0
    localStorage.setItem(NativeBridge.REVIEW_ASKED_KEY, '1.0.0');
    return NativeBridge.maybeAskReview('test-new-ver').then(r => ({
      r, askedVer: localStorage.getItem(NativeBridge.REVIEW_ASKED_KEY)
    }));
  });
  ok(newVer.r && newVer.r.asked === true && newVer.askedVer === '1.0.1', `new app version can prompt again (${JSON.stringify(newVer.r)})`);

  // endRun hook (after a finished run, after the shop continuation) requests once
  // Do not replace window.__calls — the mock plugin closes over the original array.
  const viaEnd = await p.evaluate(() => {
    localStorage.setItem(NativeBridge.REVIEW_FIRST_KEY, NativeBridge.reviewYesterday());
    localStorage.removeItem(NativeBridge.REVIEW_ASKED_KEY);
    const before = (window.__calls || []).filter(x => x === 'store.requestReview').length;
    let continued = false;
    return new Promise(r => {
      endRun(() => { continued = true; r(); });
    }).then(() => ({
      continued,
      added: (window.__calls || []).filter(x => x === 'store.requestReview').length - before,
      askedVer: localStorage.getItem(NativeBridge.REVIEW_ASKED_KEY)
    }));
  });
  ok(viaEnd.continued && viaEnd.added === 1 && viaEnd.askedVer === '1.0.1', `endRun hook requests review after the continuation (added=${viaEnd.added})`);

  const viaEnd2 = await p.evaluate(() => {
    let continued = false;
    const before = (window.__calls || []).filter(x => x === 'store.requestReview').length;
    return new Promise(r => {
      endRun(() => { continued = true; r(); });
    }).then(() => ({
      continued,
      added: (window.__calls || []).filter(x => x === 'store.requestReview').length - before
    }));
  });
  ok(viaEnd2.continued && viaEnd2.added === 0, 'endRun hook does not request again in the same version');

  // Returning to the title (not the cold-launch one) may also prompt
  const viaTitle = await p.evaluate(() => {
    localStorage.setItem(NativeBridge.REVIEW_FIRST_KEY, NativeBridge.reviewYesterday());
    localStorage.removeItem(NativeBridge.REVIEW_ASKED_KEY);
    const before = (window.__calls || []).filter(x => x === 'store.requestReview').length;
    showStartScreen();
    return {
      added: (window.__calls || []).filter(x => x === 'store.requestReview').length - before,
      askedVer: localStorage.getItem(NativeBridge.REVIEW_ASKED_KEY)
    };
  });
  ok(viaTitle.added === 1 && viaTitle.askedVer === '1.0.1', `returning to the title can prompt (added=${viaTitle.added})`);

  ok(p.errs.length === 0, 'review prompt: zero JS errors ' + p.errs.join(' | '));
  await p.context().close();

  // Web fallback never talks to StoreKit
  const web = await page('zh-CN', null, 'zh');
  const webOut = await web.evaluate(() => NativeBridge.maybeAskReview('web').then(r => r));
  ok(webOut && webOut.asked === false && webOut.reason === 'no-plugin', `web fallback: no native review call (${JSON.stringify(webOut)})`);
  ok(web.errs.length === 0, 'web review: zero JS errors ' + web.errs.join(' | '));
  await web.context().close();

  /* ---------- official in-game kitten screenshots (zh / ja / en) ---------- */
  console.log('\n[shots] whack_kitten_final_{zh,ja,en}');
  for (const [l, loc] of [['zh', 'zh-CN'], ['ja', 'ja-JP'], ['en', 'en-US']]) {
    const sp = await page(loc, null, l);
    await sp.evaluate((lang) => {
      if (typeof setLang === 'function') setLang(lang);
      if (typeof P !== 'undefined') P.floor = 3; // shorter 'need' so the zh status fits on one line
    }, l);
    const opened = await openWhack(sp);
    ok(opened.ok, `${l} screenshot: puzzle opened`);
    await sp.evaluate(() => {
      if (typeof setMsg === 'function') setMsg('');
      const msg = document.getElementById('msg');
      if (msg) { msg.textContent = ''; msg.hidden = true; msg.style.setProperty('display', 'none', 'important'); }
      if (typeof pzClearTimer === 'function') pzClearTimer();
      if (PZ) { PZ.counting = false; PZ.paused = false; }
      const puz = PZ.puzzle;
      puz.up = 4; puz.isKitten = true; puz.wasKitten = true; puz.upToken = (puz.upToken || 0) + 1;
      puz.hits = 3; puz.misses = 0;
      if (typeof pzStatus === 'function') pzStatus();
      paintWhack();
    });
    await sp.waitForTimeout(400);
    await sp.screenshot({ path: `${LSHOTS}/whack_kitten_final_${l}.png` });
    const vis = await sp.evaluate(({ src, flags }) => {
      const re = new RegExp(src, flags);
      const hint = (document.getElementById('pzHint') || {}).textContent || '';
      const kit = document.querySelectorAll('.whackHole')[4];
      return { hintOk: re.test(hint), kitten: !!(kit && kit.classList.contains('kitten') && kit.classList.contains('up')), hint };
    }, { src: HINT[l].ph.source, flags: HINT[l].ph.flags });
    ok(vis.kitten && vis.hintOk, `${l} screenshot: kitten up and new hint visible`);
    ok(sp.errs.length === 0, `${l} screenshot: zero JS errors ` + sp.errs.join(' | '));
    await sp.context().close();
  }

  await b.close();
  console.log(`\n${n - fails}/${n} checks passed`);
  process.exit(fails ? 1 : 0);
})().catch(e => { console.error(e); process.exit(1); });
