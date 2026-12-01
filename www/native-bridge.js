/*!
 * native-bridge.js — にゃんにゃん宝さがし / 喵喵寻宝记 / Meow Treasure Hunt
 *
 * Loaded by www/index.html AFTER the game's own scripts (scripts/sync-web.mjs adds the tag).
 * The game file itself is never edited by hand. This file re-points a handful of the game's
 * global functions to native services, and also applies a few iOS-layer gameplay patches
 * (kitten in 敲敲小老鼠, help text, interstitial every 2 finished runs) that stay here so
 * `sync-web.mjs` can recopy v3 without losing them.
 *
 *   showAd(opt, cb)     -> Google AdMob (rewarded for revive / bonus floor, interstitial every 2 runs)
 *   iapBuyNoAds()       -> StoreKit 2 purchase of com.fhao.meowtreasurehunt.noads (+ startup entitlement sync)
 *   renderSettings()    -> original settings + "Account & Cloud Save / Restore Purchases / Legal / Delete Account"
 *   saveProf()          -> original local save + debounced Firestore cloud save (users/{uid}) when signed in
 *   T(id, v)            -> original text; only the no-ads price label follows StoreKit's displayPrice
 *   #btnStartPlay       -> (native) first tap: Sign in with Apple / Google / Play as Guest popup, then the game starts as before
 *   endRun / showStartScreen -> (native) on calendar day 2+ after first launch, request Apple's in-app rating once per version
 *
 * On the web (no Capacitor) everything falls back to the original behaviour.
 */
(function () {
  'use strict';

  var CFG = {
    productId: 'com.fhao.meowtreasurehunt.noads',
    admob: {
      rewarded: 'ca-app-pub-4639269024657899/6482806307',
      interstitial: 'ca-app-pub-4639269024657899/2160417916'
    },
    // Replaced automatically by CI with https://<owner>.github.io/<repo>/ (see .github/workflows/ios-testflight.yml)
    docsBase: '__DOCS_BASE__',
    supportEmail: 'fhao416155@gmail.com',
    cloudDebounceMs: 20000
  };
  if (CFG.docsBase.indexOf('__') === 0) CFG.docsBase = 'docs/';

  var W = window;
  var Cap = W.Capacitor;
  var NATIVE = !!(Cap && typeof Cap.isNativePlatform === 'function' && Cap.isNativePlatform());
  function plug(name) {
    if (!NATIVE) return null;
    var p = Cap.Plugins && Cap.Plugins[name];
    return p || null;
  }
  var AdMob = plug('AdMob');
  var Store = plug('NativeStoreKit');
  var Auth = plug('FirebaseAuthentication');
  var Fs = plug('FirebaseFirestore');

  function has(fn) { return typeof W[fn] === 'function'; }
  function el(id) { return document.getElementById(id); }
  function lang() { try { return (typeof LANG !== 'undefined' && LANG) || 'zh'; } catch (e) { return 'zh'; } }
  function log() { try { console.log.apply(console, ['[native]'].concat([].slice.call(arguments))); } catch (e) {} }
  function errText(e) { return (e && (e.message || e.errorMessage || e.code)) || String(e || ''); }
  function isCancel(e) {
    var s = (errText(e) + ' ' + ((e && e.code) || '')).toLowerCase();
    return /cancel|1001|-5|12501|user ?canceled|aborted/.test(s);
  }
  function profile() { try { return P; } catch (e) { return null; } }
  function escapeHtml(s) { return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) { return ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]; }); }

  document.documentElement.classList.add(NATIVE ? 'nb-native' : 'nb-web');

  /* ------------------------------------------------------------------ i18n */
  var STR = {
    zh: {
      acc: '账号与云存档', apple: '通过 Apple 登录', google: '通过 Google 登录',
      note: '登录后进度会自动备份到云端，换手机也能继续玩。不登录也可以照常游戏。',
      signedIn: '已登录', viaApple: 'Apple 账号', viaGoogle: 'Google 账号',
      lastSync: '上次云同步：{t}', never: '尚未同步',
      upload: '立即保存到云端', uploadD: '把本机进度上传到云端',
      download: '从云端读取存档', downloadD: '用云端存档覆盖本机进度',
      signOut: '退出登录', signOutD: '本机进度会保留',
      purch: '购买', restore: '恢复购买', restoreD: '重装或换机后，免费恢复「{n}」',
      legal: '条款与帮助', privacy: '隐私政策', terms: '使用条款', support: '帮助与支持',
      del: '删除账号', delD: '永久删除云端存档和登录账号',
      del1T: '删除账号？', del1: '将永久删除你的登录账号和云端存档，删除后无法恢复。<br>本机上的游戏进度会保留；已购买的「{n}」随时可以通过「恢复购买」找回。', del1Y: '继续',
      del2T: '最后确认', del2: '真的要删除吗？此操作无法撤销。<br>接下来需要再验证一次你的 {p}。', del2Y: '永久删除',
      delDone: '账号和云端存档已删除。', delFail: '删除失败：{e}', mismatch: '验证的账号与当前账号不一致，已取消删除。',
      signedInOk: '登录成功！', signInFail: '登录失败，请稍后再试。', signedOut: '已退出登录。',
      cloudT: '发现云端存档', cloud: '云端：第 {f} 层 · 🪙{g}（{t}）<br>本机：第 {f2} 层 · 🪙{g2}<br><br>要用云端存档覆盖本机进度吗？<br><span style="font-size:12px;opacity:.85">选“取消”则保留本机进度，之后会覆盖云端。</span>', cloudY: '使用云端存档',
      loadT: '读取云端存档', load: '用云端存档（第 {f} 层 · 🪙{g}）覆盖本机进度（第 {f2} 层 · 🪙{g2}）？', loadY: '读取',
      uploaded: '已保存到云端 ✓', uploadFail: '云端保存失败，请检查网络。', noCloud: '云端还没有存档。', loading: '正在读取云端存档…', loadFail: '读取失败，请检查网络。',
      restoreOk: '已恢复「{n}」✓', restoreNone: '没有找到可恢复的购买记录。', restoreFail: '恢复失败，请检查网络后重试。',
      buyOk: '购买成功，感谢支持！', buyPending: '购买等待确认中（例如需要家长同意），确认后会自动生效。', buyFail: '购买未完成：{e}',
      appOnly: '此功能仅在 App 版中可用。', working: '处理中…', adLoading: '广告加载中…',
      loginT: '账号登录', guest: '游客直接玩', loginCancel: '已取消登录。'
    },
    ja: {
      acc: 'アカウントとクラウドセーブ', apple: 'Appleでサインイン', google: 'Googleでサインイン',
      note: 'サインインすると進行状況がクラウドに自動で保存され、機種変更しても続きから遊べます。サインインしなくても遊べます。',
      signedIn: 'サインイン中', viaApple: 'Apple アカウント', viaGoogle: 'Google アカウント',
      lastSync: '最終クラウド同期：{t}', never: 'まだ同期していません',
      upload: '今すぐクラウドに保存', uploadD: 'この端末の進行状況をアップロード',
      download: 'クラウドから読みこむ', downloadD: 'クラウドのデータでこの端末を上書き',
      signOut: 'サインアウト', signOutD: 'この端末の進行状況は残ります',
      purch: '購入', restore: '購入を復元', restoreD: '再インストールや機種変更のあとに「{n}」を無料で復元',
      legal: '規約とサポート', privacy: 'プライバシーポリシー', terms: '利用規約', support: 'サポート',
      del: 'アカウントを削除', delD: 'クラウドセーブとアカウントを完全に削除',
      del1T: 'アカウントを削除しますか？', del1: 'アカウントとクラウドセーブが完全に削除され、元に戻せません。<br>この端末の進行状況は残ります。購入済みの「{n}」は「購入を復元」でいつでも戻せます。', del1Y: '次へ',
      del2T: '最終確認', del2: '本当に削除しますか？この操作は取り消せません。<br>このあと、もう一度 {p} の確認が必要です。', del2Y: '完全に削除',
      delDone: 'アカウントとクラウドセーブを削除しました。', delFail: '削除できませんでした：{e}', mismatch: '確認したアカウントが現在のアカウントと違うため、削除を中止しました。',
      signedInOk: 'サインインしました！', signInFail: 'サインインできませんでした。時間をおいてお試しください。', signedOut: 'サインアウトしました。',
      cloudT: 'クラウドセーブがあります', cloud: 'クラウド：地下 {f} 階・🪙{g}（{t}）<br>この端末：地下 {f2} 階・🪙{g2}<br><br>クラウドのデータでこの端末を上書きしますか？<br><span style="font-size:12px;opacity:.85">「キャンセル」でこの端末のデータを残し、あとでクラウドを上書きします。</span>', cloudY: 'クラウドを使う',
      loadT: 'クラウドから読みこむ', load: 'クラウドのデータ（地下 {f} 階・🪙{g}）でこの端末（地下 {f2} 階・🪙{g2}）を上書きしますか？', loadY: '読みこむ',
      uploaded: 'クラウドに保存しました ✓', uploadFail: 'クラウドに保存できませんでした。通信環境をご確認ください。', noCloud: 'クラウドにはまだデータがありません。', loading: 'クラウドから読みこみ中…', loadFail: '読みこめませんでした。通信環境をご確認ください。',
      restoreOk: '「{n}」を復元しました ✓', restoreNone: '復元できる購入が見つかりませんでした。', restoreFail: '復元できませんでした。通信環境をご確認のうえ、もう一度お試しください。',
      buyOk: 'ご購入ありがとうございます！', buyPending: '購入の承認待ちです（保護者の承認など）。承認されると自動で反映されます。', buyFail: '購入が完了しませんでした：{e}',
      appOnly: 'この機能はアプリ版でのみ使えます。', working: '処理中…', adLoading: '広告を読みこみ中…',
      loginT: 'ログイン', guest: 'ゲストであそぶ', loginCancel: 'サインインをキャンセルしました。'
    },
    en: {
      acc: 'Account & Cloud Save', apple: 'Sign in with Apple', google: 'Sign in with Google',
      note: 'Sign in to back up your progress to the cloud automatically and keep playing on a new phone. You can also play without signing in.',
      signedIn: 'Signed in', viaApple: 'Apple Account', viaGoogle: 'Google Account',
      lastSync: 'Last cloud sync: {t}', never: 'Not synced yet',
      upload: 'Save to Cloud Now', uploadD: "Upload this device's progress",
      download: 'Load from Cloud', downloadD: "Replace this device's progress with the cloud save",
      signOut: 'Sign Out', signOutD: 'Progress on this device is kept',
      purch: 'Purchases', restore: 'Restore Purchases', restoreD: 'Get "{n}" back for free after reinstalling or changing phones',
      legal: 'Legal & Help', privacy: 'Privacy Policy', terms: 'Terms of Use', support: 'Support',
      del: 'Delete Account', delD: 'Permanently delete your cloud save and account',
      del1T: 'Delete account?', del1: 'Your account and cloud save will be permanently deleted. This cannot be undone.<br>Progress on this device is kept, and "{n}" can always be recovered with Restore Purchases.', del1Y: 'Continue',
      del2T: 'Final confirmation', del2: 'Really delete? This cannot be undone.<br>Next, please verify your {p} once more.', del2Y: 'Delete forever',
      delDone: 'Your account and cloud save were deleted.', delFail: 'Could not delete: {e}', mismatch: 'The verified account does not match the signed-in account. Deletion cancelled.',
      signedInOk: 'Signed in!', signInFail: 'Sign-in failed. Please try again later.', signedOut: 'Signed out.',
      cloudT: 'Cloud save found', cloud: 'Cloud: Floor {f} · 🪙{g} ({t})<br>This device: Floor {f2} · 🪙{g2}<br><br>Replace this device\'s progress with the cloud save?<br><span style="font-size:12px;opacity:.85">Choose "Cancel" to keep this device\'s progress; it will overwrite the cloud later.</span>', cloudY: 'Use cloud save',
      loadT: 'Load from cloud', load: 'Replace this device (Floor {f2} · 🪙{g2}) with the cloud save (Floor {f} · 🪙{g})?', loadY: 'Load',
      uploaded: 'Saved to cloud ✓', uploadFail: 'Cloud save failed. Please check your connection.', noCloud: 'No cloud save yet.', loading: 'Loading cloud save…', loadFail: 'Could not load. Please check your connection.',
      restoreOk: '"{n}" restored ✓', restoreNone: 'No purchases to restore were found.', restoreFail: 'Restore failed. Please check your connection and try again.',
      buyOk: 'Thank you for your purchase!', buyPending: 'Purchase pending approval (e.g. Ask to Buy). It will apply automatically once approved.', buyFail: 'Purchase not completed: {e}',
      appOnly: 'Available in the app only.', working: 'Working…', adLoading: 'Loading ad…',
      loginT: 'Sign In', guest: 'Play as Guest', loginCancel: 'Sign-in cancelled.'
    }
  };
  function L(key, vars) {
    var pack = STR[lang()] || STR.en;
    var s = pack[key] != null ? pack[key] : (STR.en[key] || key);
    if (vars) s = s.replace(/\{(\w+)\}/g, function (m, k) { return vars[k] != null ? vars[k] : m; });
    return s;
  }
  function noAdsName() { try { return T('shop.noAds'); } catch (e) { return L('purch'); } }

  /* ------------------------------------------------------------------ styles (scoped, additive) */
  var css = document.createElement('style');
  css.id = 'nbStyle';
  css.textContent = [
    '.lBtn.nbOn{opacity:1;cursor:pointer}',
    '.lBtn.nbOn:active{transform:translateY(1px)}',
    '.lBtn.a.nbOn svg path{fill:#fff}',
    'a.sRow.nbLink{text-decoration:none;color:inherit}',
    '.sRow .nbIc{width:24px;height:24px;flex:0 0 24px}',
    '#nbAcc{margin-top:6px}',
    '#nbAcc .nbWho{display:flex;align-items:center;gap:10px}',
    '#nbAcc .nbWho .tt{word-break:break-all}',
    '#nbMsg:empty{display:none}',
    '#nbToast{position:fixed;left:50%;bottom:calc(max(18px, env(safe-area-inset-bottom)) + 70px);transform:translateX(-50%) translateY(10px);z-index:2147483000;',
    ' max-width:86vw;padding:10px 16px;border-radius:14px;background:rgba(26,15,8,.94);color:#ffe3a0;font-weight:800;font-size:14px;line-height:1.4;',
    ' box-shadow:0 0 0 1.5px #c9a24a,0 6px 18px rgba(0,0,0,.5);opacity:0;pointer-events:none;transition:opacity .2s ease,transform .2s ease;text-align:center}',
    '#nbToast.show{opacity:1;transform:translateX(-50%) translateY(0)}',
    'html.nb-native,html.nb-native body{-webkit-touch-callout:none;overscroll-behavior:none}',
    'html.nb-native input,html.nb-native textarea{-webkit-user-select:text;user-select:text}',
    /* first-launch login: three equal buttons fully inside the inner dark panel of the wood frame */
    '#nbLogin .pzWell{padding:16px 32px 16px !important;box-sizing:border-box}',
    '#nbLoginBody{display:flex;flex-direction:column;align-items:stretch;gap:12px;width:100%;box-sizing:border-box;margin:0;padding:0}',
    '#nbLoginBody>button{box-sizing:border-box;width:100%;height:50px;min-height:50px;max-height:50px;margin:0;border-radius:12px;flex:0 0 50px}',
    '#nbLoginBody>.lBtn{opacity:1;cursor:pointer}',
    '#nbLoginBody>.mbtn.woodBtn{min-width:0;min-height:50px;padding:0 14px;font-size:15px;font-weight:800;display:flex;align-items:center;justify-content:center;overflow:hidden;background-size:220% 280%;background-position:center;box-shadow:inset 0 0 0 2px #d4b06a,inset 0 0 0 3px #3a240c}'
  ].join('\n');
  document.head.appendChild(css);

  var toastTimer = null;
  function toast(msg, ms) {
    var t = el('nbToast');
    if (!t) { t = document.createElement('div'); t.id = 'nbToast'; t.setAttribute('role', 'status'); t.setAttribute('aria-live', 'polite'); document.body.appendChild(t); }
    t.textContent = msg;
    t.classList.add('show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () { t.classList.remove('show'); }, ms || 2600);
  }
  function setNbMsg(txt, ok) {
    var m = el('nbMsg');
    if (m && el('mSettings') && el('mSettings').classList.contains('show')) { m.textContent = txt; m.className = 'saveMsg ' + (ok ? 'ok' : 'err'); }
    else toast(txt);
  }

  /* ------------------------------------------------------------------ no-ads entitlement */
  function shopOpen() { var s = el('mShop'); return !!(s && s.classList.contains('show')); }
  function refreshAfterNoAds() {
    try { if (has('syncMails')) syncMails(); } catch (e) {}
    try { if (has('saveProf')) saveProf(); } catch (e) {}
    try { if (shopOpen() && has('renderShop')) renderShop(); } catch (e) {}
    try { if (has('updateStartGold')) updateStartGold(); } catch (e) {}
    try { if (has('updateMailBadge')) updateMailBadge(); } catch (e) {}
    try { if (has('updateAdCtas')) updateAdCtas(); } catch (e) {}
  }
  /* Same state change the game's own (test) purchase performs — nothing more. */
  function grantNoAds() {
    var p = profile(); if (!p) return;
    if (p.noAds) return;
    p.noAds = true;
    if (!p.noAdsSince) p.noAdsSince = (has('todayYMD') ? todayYMD() : new Date().toISOString().slice(0, 10));
    refreshAfterNoAds();
    log('noAds granted');
  }
  function revokeNoAds() {
    var p = profile(); if (!p || !p.noAds) return;
    p.noAds = false;
    refreshAfterNoAds();
    log('noAds revoked (refund)');
  }

  /* ------------------------------------------------------------------ StoreKit 2 IAP */
  var storePrice = null; // localized App Store price, e.g. "¥1,500" / "$9.99"
  var origBuy = W.iapBuyNoAds;
  var buying = false;
  function nativeBuyNoAds() {
    var p = profile();
    if (!p || p.noAds || buying) return;
    buying = true;
    toast(L('working'), 1500);
    Store.purchase({ productId: CFG.productId }).then(function (r) {
      buying = false;
      if (r && r.purchased) { grantNoAds(); toast(L('buyOk'), 3000); }
      else if (r && r.pending) toast(L('buyPending'), 4500);
      refreshPrice();
    }).catch(function (e) {
      buying = false;
      if (!isCancel(e)) toast(L('buyFail', { e: errText(e) }), 4000);
      refreshPrice();
    });
  }
  if (Store && typeof origBuy === 'function') {
    W.iapBuyNoAds = nativeBuyNoAds;
  }

  /* Show the App Store's localized price (StoreKit displayPrice) wherever the game shows the no-ads price.
     The game's own strings carry a default like "¥1500"; whatever currency amount they contain
     (US$9.99, $9.99, ¥1,500, ¥1500, ￥1500 ...) is swapped for storePrice once StoreKit has answered.
     Before that the default stays. Only no-ads strings are touched. */
  var PRICE_RE = /(?:[A-Za-z]{2,3})?[$¥￥€£₩]\s?\d+(?:[,.\u00a0]\d+)*/g;
  function withStorePrice(id, s) {
    if (!storePrice || typeof s !== 'string' || typeof id !== 'string') return s;
    if (!/noads/i.test(id) || /owned/i.test(id)) return s;
    return s.replace(PRICE_RE, function () { return storePrice; });
  }
  var origT = W.T;
  if (Store && typeof origT === 'function') {
    W.T = function (id, v) { return withStorePrice(id, origT.apply(this, arguments)); };
  }
  function refreshPrice() {
    if (!Store) return Promise.resolve();
    return Store.getProduct({ productId: CFG.productId }).then(function (p) {
      if (p && p.displayPrice && p.displayPrice !== storePrice) { storePrice = p.displayPrice; if (shopOpen() && has('renderShop')) renderShop(); }
    }).catch(function (e) { log('getProduct failed', errText(e)); });
  }

  function restorePurchases() {
    if (!Store) { setNbMsg(L('appOnly'), false); return; }
    setNbMsg(L('working'), true);
    Store.restore({ productId: CFG.productId }).then(function (r) {
      if (r && r.active) { grantNoAds(); setNbMsg(L('restoreOk', { n: noAdsName() }), true); }
      else if (r && r.synced === false) setNbMsg(L('restoreFail'), false);
      else setNbMsg(L('restoreNone'), false);
    }).catch(function () { setNbMsg(L('restoreFail'), false); });
  }

  function initStore() {
    if (!Store) return Promise.resolve();
    try {
      Store.addListener('entitlementChanged', function (d) {
        if (!d || d.productId !== CFG.productId) return;
        if (d.active) grantNoAds(); else if (d.revoked) revokeNoAds();
      });
    } catch (e) {}
    refreshPrice();
    document.addEventListener('visibilitychange', function () { if (!document.hidden) refreshPrice(); });
    return Store.checkEntitlement({ productId: CFG.productId }).then(function (r) {
      if (r && r.active) grantNoAds();
    }).catch(function (e) { log('checkEntitlement failed', errText(e)); });
  }

  /* ------------------------------------------------------------------ AdMob */
  var origShowAd = W.showAd;
  var ads = { ready: false, testing: true, rewardedLoaded: false, interLoaded: false, busy: false, initP: null };
  var adWait = { rewarded: null, interstitial: null };

  function adOpts(id) { return { adId: id, isTesting: ads.testing }; }
  function loadRewarded() {
    if (!ads.ready || ads.rewardedLoaded) return Promise.resolve(ads.rewardedLoaded);
    return AdMob.prepareRewardVideoAd(adOpts(CFG.admob.rewarded)).then(function () { ads.rewardedLoaded = true; return true; })
      .catch(function (e) { ads.rewardedLoaded = false; log('rewarded load failed', errText(e)); return false; });
  }
  function loadInterstitial() {
    if (!ads.ready || ads.interLoaded) return Promise.resolve(ads.interLoaded);
    return AdMob.prepareInterstitial(adOpts(CFG.admob.interstitial)).then(function () { ads.interLoaded = true; return true; })
      .catch(function (e) { ads.interLoaded = false; log('interstitial load failed', errText(e)); return false; });
  }
  function preloadAds() {
    var p = profile();
    if (!ads.ready || (p && p.noAds)) return;
    loadRewarded(); loadInterstitial();
  }
  function initAds() {
    if (!AdMob) return Promise.resolve();
    if (ads.initP) return ads.initP;
    var envP = Store && Store.getEnvironment ? Store.getEnvironment().catch(function () { return { environment: 'production' }; }) : Promise.resolve({ environment: 'production' });
    ads.initP = envP.then(function (env) {
      // TestFlight / Xcode builds use Google's test ads so you never click your own live ads.
      ads.testing = !env || env.environment !== 'production';
      try {
        AdMob.addListener('onRewardedVideoAdDismissed', function () { var w = adWait.rewarded; adWait.rewarded = null; if (w) w('dismissed'); });
        AdMob.addListener('onRewardedVideoAdFailedToShow', function () { var w = adWait.rewarded; adWait.rewarded = null; if (w) w('failed'); });
        AdMob.addListener('interstitialAdDismissed', function () { var w = adWait.interstitial; adWait.interstitial = null; if (w) w('dismissed'); });
        AdMob.addListener('interstitialAdFailedToShow', function () { var w = adWait.interstitial; adWait.interstitial = null; if (w) w('failed'); });
      } catch (e) {}
      // 1) Google UMP consent (only shows a form where required, e.g. EEA/UK)
      return AdMob.requestConsentInfo().then(function (info) {
        if (info && info.isConsentFormAvailable && info.status === 'REQUIRED') return AdMob.showConsentForm().catch(function () {});
      }).catch(function () {});
    }).then(function () {
      // 2) App Tracking Transparency prompt (once)
      return AdMob.trackingAuthorizationStatus().then(function (s) {
        if (s && s.status === 'notDetermined') return AdMob.requestTrackingAuthorization();
      }).catch(function () {});
    }).then(function () {
      // 3) Start the SDK (content rating fits the 9+ age rating)
      return AdMob.initialize({ maxAdContentRating: 'ParentalGuidance', tagForChildDirectedTreatment: false, tagForUnderAgeOfConsent: false });
    }).then(function () {
      ads.ready = true;
      log('AdMob ready (testing=' + ads.testing + ')');
      preloadAds();
    }).catch(function (e) { log('AdMob init failed', errText(e)); });
    return ads.initP;
  }

  function audioDuck(on) {
    try { if (typeof SND !== 'undefined' && SND && SND.ctx && SND.ctx.state) { if (on) SND.ctx.suspend && SND.ctx.suspend(); else SND.ctx.resume && SND.ctx.resume(); } } catch (e) {}
  }

  function showRewarded(onReward, onCancel) {
    var go = function () {
      if (!ads.rewardedLoaded) { onReward(); return; } // no fill / offline: never block the player
      ads.busy = true; ads.rewardedLoaded = false;
      var earned = false, done = false;
      var finish = function () {
        if (done) return; done = true; ads.busy = false; audioDuck(false);
        setTimeout(function () { if (earned) onReward(); else onCancel(); loadRewarded(); }, 60);
      };
      adWait.rewarded = function (why) { if (why === 'failed') earned = true; finish(); };
      audioDuck(true);
      AdMob.showRewardVideoAd().then(function () { earned = true; })
        .catch(function (e) {
          var code = String((e && e.code) || '');
          if (code === 'REWARDED_AD_CANCELLED') return; // dismissed early; Dismissed event follows
          earned = true; adWait.rewarded = null; finish(); // could not show at all -> grant
        });
    };
    if (ads.rewardedLoaded) go();
    else { toast(L('adLoading'), 1800); loadRewarded().then(go); }
  }
  function showInterstitial(after) {
    if (!ads.interLoaded) { after(); loadInterstitial(); return; }
    ads.busy = true; ads.interLoaded = false;
    var done = false;
    var finish = function () { if (done) return; done = true; ads.busy = false; audioDuck(false); setTimeout(function () { after(); loadInterstitial(); }, 60); };
    adWait.interstitial = finish;
    audioDuck(true);
    AdMob.showInterstitial().catch(function () { adWait.interstitial = null; finish(); });
  }

  if (AdMob && typeof origShowAd === 'function') {
    W.showAd = function (opt, cb) {
      opt = opt || {};
      var p = profile();
      if (p && p.noAds) { if (cb) cb(); return; }
      var call = function () { if (cb) cb(); };
      if (!ads.ready || ads.busy) { call(); return; }
      // run-end break (forced, no custom texts) -> interstitial; revive / bonus floor -> rewarded
      var isInterstitial = !!opt.forced && !opt.head && !opt.close;
      if (isInterstitial) { showInterstitial(call); return; }
      var isRevive = has('reviveInPlace') && cb === W.reviveInPlace;
      showRewarded(call, function () {
        // closed before the reward: put the player back where they were (nothing is lost)
        try {
          if (isRevive) { if (has('showModal')) showModal('mEnd'); }
          else if (el('mBonus') && has('showModal')) showModal('mBonus');
        } catch (e) {}
      });
    };
  }

  /* ------------------------------------------------------------------ Firebase Auth + Firestore cloud save */
  var acct = { user: null, busy: false };
  var SYNC_KEY = 'wb_cloud_sync';
  function syncInfo() { try { return JSON.parse(localStorage.getItem(SYNC_KEY) || 'null') || {}; } catch (e) { return {}; } }
  function setSyncInfo(o) { try { localStorage.setItem(SYNC_KEY, JSON.stringify(o)); } catch (e) {} }
  function profKey() { try { return PROF_KEY; } catch (e) { return 'wabao_profile_v2'; } }
  function introKey() { try { return INTRO_KEY; } catch (e) { return 'wabao_intro_seen'; } }
  function providerOf(u) {
    var ids = ((u && u.providerData) || []).map(function (x) { return x.providerId; });
    if (u && u.providerId && ids.indexOf(u.providerId) < 0) ids.push(u.providerId);
    return ids.indexOf('apple.com') >= 0 ? 'apple.com' : (ids.indexOf('google.com') >= 0 ? 'google.com' : (ids[0] || ''));
  }
  function docRef() { return 'users/' + acct.user.uid; }
  function fmtTime(ms) {
    if (!ms) return L('never');
    try { return new Date(ms).toLocaleString(lang() === 'zh' ? 'zh-CN' : lang(), { month: 'numeric', day: 'numeric', hour: '2-digit', minute: '2-digit' }); } catch (e) { return new Date(ms).toISOString(); }
  }
  function appVersion() { try { return T('set.ver'); } catch (e) { return '1.0.0'; } }

  /* Everything the game keeps in localStorage (profile, tutorial/intro flags, language, sound). */
  function collectLocal() {
    try { if (typeof origSaveProf === 'function') origSaveProf(); } catch (e) {}
    var ls = {};
    for (var i = 0; i < localStorage.length; i++) {
      var k = localStorage.key(i);
      if (k && /^(wabao_|wb_)/.test(k) && k !== SYNC_KEY && k !== 'wabao_login') ls[k] = localStorage.getItem(k);
    }
    var p = profile() || {};
    return { schema: 1, updatedAt: Date.now(), floor: p.floor | 0, gold: p.gold | 0, appVersion: appVersion(), platform: 'ios', ls: ls };
  }
  function cloudSummary(d) {
    var f = d.floor | 0, g = d.gold | 0;
    try { var pp = JSON.parse((d.ls || {})[profKey()] || 'null'); if (pp) { f = pp.floor | 0 || f; g = pp.gold | 0; } } catch (e) {}
    return { f: f || 1, g: g, t: fmtTime(d.updatedAt) };
  }
  function localSummary() { var p = profile() || {}; var g = p.gold | 0; try { if (has('shopGold')) g = shopGold(); } catch (e) {} return { f2: p.floor | 0 || 1, g2: g }; }

  var dirty = false, upTimer = null, uploading = null;
  function uploadNow(manual) {
    if (!Fs || !acct.user || applying) return Promise.resolve(false);
    if (uploading) return uploading;
    clearTimeout(upTimer); upTimer = null;
    var data = collectLocal();
    var uid = acct.user.uid;
    uploading = Fs.setDocument({ reference: 'users/' + uid, data: data, merge: false }).then(function () {
      dirty = false; uploading = null;
      setSyncInfo({ uid: uid, at: data.updatedAt });
      if (manual) setNbMsg(L('uploaded'), true);
      rerenderSettings();
      return true;
    }).catch(function (e) {
      uploading = null; log('cloud upload failed', errText(e));
      if (manual) setNbMsg(L('uploadFail'), false);
      return false;
    });
    return uploading;
  }
  function markDirty() {
    if (!acct.user || applying) return;
    dirty = true;
    if (!upTimer) upTimer = setTimeout(function () { upTimer = null; if (dirty) uploadNow(false); }, CFG.cloudDebounceMs);
  }
  document.addEventListener('visibilitychange', function () { if (document.hidden && dirty && acct.user) uploadNow(false); });

  /* Write a cloud snapshot back to localStorage and reload (exactly what the game's own save-code import does). */
  var applying = false;
  function applyCloud(d) {
    // From here until the reload nothing may write the old in-memory profile back.
    applying = true; dirty = false; clearTimeout(upTimer); upTimer = null;
    W.saveProf = function () {};
    var ls = d.ls || {};
    var p = profile() || {};
    // The no-ads purchase belongs to the Apple ID (StoreKit), not to the cloud copy:
    // keep this device's state; "Restore Purchases" / the startup check grant it if owned.
    try {
      var np = JSON.parse(ls[profKey()] || 'null');
      if (np) {
        np.noAds = !!p.noAds;
        np.noAdsSince = p.noAds ? (p.noAdsSince || '') : '';
        if (!np.noAds && Array.isArray(np.mails)) np.mails = np.mails.filter(function (m) { return !m || m.type !== 'dailyGold' || m.claimed; });
        ls[profKey()] = JSON.stringify(np);
      }
    } catch (e) {}
    try {
      Object.keys(ls).forEach(function (k) { if (/^(wabao_|wb_)/.test(k) && typeof ls[k] === 'string') localStorage.setItem(k, ls[k]); });
      if (!ls[introKey()]) localStorage.setItem(introKey(), '1');
    } catch (e) {}
    setSyncInfo({ uid: acct.user && acct.user.uid, at: d.updatedAt || Date.now() });
    try { if (has('setMsg')) setMsg(T('save.loading')); } catch (e) {}
    var DEBUGQ = (typeof DEBUG !== 'undefined' && DEBUG) ? location.search : '';
    setTimeout(function () { location.replace(location.pathname + DEBUGQ); }, 150);
  }
  function fetchCloud() {
    return Fs.getDocument({ reference: docRef() }).then(function (r) { return (r && r.snapshot && r.snapshot.data) || null; });
  }
  /* After a fresh sign-in: offer the cloud copy if it differs, otherwise upload this device. */
  function reconcileAfterSignIn() {
    return fetchCloud().then(function (d) {
      if (!d || !d.ls) return uploadNow(false);
      var info = syncInfo();
      if (info.uid === acct.user.uid && info.at && d.updatedAt && d.updatedAt <= info.at) return uploadNow(false);
      var c = cloudSummary(d), l = localSummary();
      confirmBox({ title: L('cloudT'), html: L('cloud', { f: c.f, g: c.g, t: escapeHtml(c.t), f2: l.f2, g2: l.g2 }), yes: L('cloudY') }, function () { applyCloud(d); });
      // "Cancel" keeps this device: mark synced so the next save overwrites the cloud.
      setSyncInfo({ uid: acct.user.uid, at: d.updatedAt || Date.now() });
      markDirty();
    }).catch(function (e) { log('cloud fetch failed', errText(e)); });
  }
  function loadFromCloud() {
    if (!acct.user || !Fs) return;
    setNbMsg(L('loading'), true);
    fetchCloud().then(function (d) {
      if (!d || !d.ls) { setNbMsg(L('noCloud'), false); return; }
      setNbMsg('', true);
      var c = cloudSummary(d), l = localSummary();
      confirmBox({ title: L('loadT'), html: L('load', { f: c.f, g: c.g, f2: l.f2, g2: l.g2 }), yes: L('loadY'), danger: true }, function () { applyCloud(d); });
    }).catch(function () { setNbMsg(L('loadFail'), false); });
  }

  var reconcileP = null, lastSignInErr = '';
  function signIn(provider) {
    if (!Auth) { setNbMsg(L('appOnly'), false); return Promise.resolve(null); }
    if (acct.busy) return Promise.resolve(null);
    acct.busy = true; lastSignInErr = '';
    var fn = provider === 'apple.com' ? Auth.signInWithApple() : Auth.signInWithGoogle();
    return fn.then(function (res) {
      acct.busy = false;
      acct.user = (res && res.user) || null;
      rerenderSettings();
      if (acct.user) { setNbMsg(L('signedInOk'), true); reconcileP = reconcileAfterSignIn(); }
      return res;
    }).catch(function (e) {
      acct.busy = false;
      lastSignInErr = isCancel(e) ? 'cancel' : 'fail';
      if (!isCancel(e)) setNbMsg(L('signInFail'), false);
      log('sign-in failed', errText(e));
      return null;
    });
  }
  function signOut() {
    if (!Auth) return;
    var go = function () { return Auth.signOut().then(function () { acct.user = null; setSyncInfo({}); rerenderSettings(); setNbMsg(L('signedOut'), true); }); };
    (dirty ? uploadNow(false) : Promise.resolve()).then(go, go).catch(function () {});
  }

  /* Apple 5.1.1(v): in-app account deletion = Firestore users/{uid} + Firebase Auth user (+ Apple token revoke). */
  function deleteAccount() {
    if (!acct.user || !Auth) return;
    var prov = providerOf(acct.user);
    var pName = prov === 'google.com' ? L('viaGoogle') : L('viaApple');
    confirmBox({ title: L('del1T'), html: L('del1', { n: escapeHtml(noAdsName()) }), yes: L('del1Y'), danger: true }, function () {
      setTimeout(function () {
        confirmBox({ title: L('del2T'), html: L('del2', { p: pName }), yes: L('del2Y'), danger: true }, function () { doDelete(prov); });
      }, 30);
    });
  }
  function doDelete(prov) {
    var uid = acct.user.uid;
    acct.busy = true;
    clearTimeout(upTimer); upTimer = null; dirty = false;
    setNbMsg(L('working'), true);
    // Fresh re-authentication (Firebase requires a recent login; Apple also needs the auth code to revoke).
    var reauth = prov === 'google.com' ? Auth.signInWithGoogle() : Auth.signInWithApple();
    reauth.then(function (res) {
      var u = res && res.user;
      if (!u || u.uid !== uid) {
        acct.user = u || null; acct.busy = false; rerenderSettings();
        setNbMsg(L('mismatch'), false);
        throw { handled: true };
      }
      var code = res.credential && res.credential.authorizationCode;
      var revoke = (prov === 'apple.com' && code && Auth.revokeAccessToken) ? Auth.revokeAccessToken({ token: code }).catch(function (e) { log('apple revoke failed', errText(e)); }) : Promise.resolve();
      return revoke
        .then(function () { return Fs ? Fs.deleteDocument({ reference: 'users/' + uid }) : null; })
        .then(function () { return Auth.deleteUser(); });
    }).then(function () {
      acct.user = null; acct.busy = false; setSyncInfo({});
      rerenderSettings();
      setNbMsg(L('delDone'), true);
    }).catch(function (e) {
      acct.busy = false;
      if (e && e.handled) return;
      rerenderSettings();
      if (isCancel(e)) setNbMsg('', true); else setNbMsg(L('delFail', { e: errText(e) }), false);
    });
  }

  function initAuth() {
    if (!Auth) return Promise.resolve();
    try {
      Auth.addListener('authStateChange', function (ch) {
        var u = (ch && ch.user) || null;
        var was = acct.user && acct.user.uid;
        acct.user = u;
        if ((u && u.uid) !== was) rerenderSettings();
      });
    } catch (e) {}
    return Auth.getCurrentUser().then(function (r) {
      acct.user = (r && r.user) || null;
      if (acct.user) whenIdle(reconcileAfterSignIn);
    }).catch(function () {});
  }
  /* Still signed in at launch (iOS keeps the Firebase session even after a reinstall):
     wait until the intro / other popups are gone, then offer a newer cloud copy if there is one. */
  function whenIdle(fn, tries) {
    tries = tries || 0;
    var busy = (el('cutscene') && el('cutscene').classList.contains('show')) ||
      (has('anyModalOpen') && (function () { try { return anyModalOpen(); } catch (e) { return false; } })()) ||
      (el('adFull') && el('adFull').classList.contains('show'));
    if (busy && tries < 240) { setTimeout(function () { whenIdle(fn, tries + 1); }, 1000); return; }
    fn();
  }

  /* "Clear save data" in settings: forget the sync marker too, so the next launch offers the cloud copy
     instead of silently overwriting it with a fresh profile. */
  var origClear = W.clearSaveNow;
  if (typeof origClear === 'function') {
    W.clearSaveNow = function () { try { localStorage.removeItem(SYNC_KEY); } catch (e) {} clearTimeout(upTimer); upTimer = null; dirty = false; acct.user = null; return origClear.apply(this, arguments); };
  }

  /* Keep the game's local save, and also schedule a cloud backup when signed in. */
  var origSaveProf = W.saveProf;
  if (Fs && typeof origSaveProf === 'function') {
    W.saveProf = function () { var r = origSaveProf.apply(this, arguments); markDirty(); return r; };
  }

  /* ------------------------------------------------------------------ settings section */
  var IC = {
    cloudUp: '<svg class="nbIc" aria-hidden="true" viewBox="0 0 24 24"><path d="M7 18h10.5a4 4 0 0 0 .6-7.95A6 6 0 0 0 6.4 9.3 4.4 4.4 0 0 0 7 18z" fill="#f3e2b8" stroke="#5a3a18" stroke-width="1.4" stroke-linejoin="round"/><path d="M12 16v-5.5M9.6 12.6 12 10.2l2.4 2.4" fill="none" stroke="#5a3a18" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>',
    cloudDown: '<svg class="nbIc" aria-hidden="true" viewBox="0 0 24 24"><path d="M7 18h10.5a4 4 0 0 0 .6-7.95A6 6 0 0 0 6.4 9.3 4.4 4.4 0 0 0 7 18z" fill="#f3e2b8" stroke="#5a3a18" stroke-width="1.4" stroke-linejoin="round"/><path d="M12 10v5.5M9.6 13.4 12 15.8l2.4-2.4" fill="none" stroke="#5a3a18" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>',
    user: '<svg class="nbIc" aria-hidden="true" viewBox="0 0 24 24"><circle cx="12" cy="8.5" r="4" fill="#f3e2b8" stroke="#5a3a18" stroke-width="1.4"/><path d="M4.5 20.5c.8-4 3.8-6 7.5-6s6.7 2 7.5 6z" fill="#f3e2b8" stroke="#5a3a18" stroke-width="1.4" stroke-linejoin="round"/></svg>',
    out: '<svg class="nbIc" aria-hidden="true" viewBox="0 0 24 24"><path d="M10 4H5v16h5" fill="none" stroke="#c9b48e" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/><path d="M14 8l4 4-4 4M18 12H9" fill="none" stroke="#c9b48e" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>',
    restore: '<svg class="nbIc" aria-hidden="true" viewBox="0 0 24 24"><path d="M6 8h12l-1.2 12H7.2z" fill="#ffd24a" stroke="#5a3a18" stroke-width="1.4" stroke-linejoin="round"/><path d="M9 8V6.5a3 3 0 0 1 6 0V8" fill="none" stroke="#5a3a18" stroke-width="1.6"/><path d="M9.5 14.2l1.8 1.8 3.4-3.6" fill="none" stroke="#5a3a18" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>',
    doc: '<svg class="nbIc" aria-hidden="true" viewBox="0 0 24 24"><path d="M6 3h9l3 3v15H6z" fill="#f3e2b8" stroke="#5a3a18" stroke-width="1.4" stroke-linejoin="round"/><path d="M9 10h6M9 13.5h6M9 17h4" stroke="#5a3a18" stroke-width="1.4" stroke-linecap="round"/></svg>',
    help: '<svg class="nbIc" aria-hidden="true" viewBox="0 0 24 24"><circle cx="12" cy="12" r="9" fill="#f3e2b8" stroke="#5a3a18" stroke-width="1.4"/><path d="M9.6 9.4a2.5 2.5 0 1 1 3.4 2.3c-.7.3-1 .8-1 1.5v.6" fill="none" stroke="#5a3a18" stroke-width="1.8" stroke-linecap="round"/><circle cx="12" cy="17" r="1.1" fill="#5a3a18"/></svg>'
  };
  function setIc(k) { try { return SET_IC[k] || ''; } catch (e) { return ''; } }
  function rowBtn(act, ic, tt, td, cls) {
    return '<button type="button" class="sRow' + (cls ? ' ' + cls : '') + '" data-nact="' + act + '">' + ic +
      '<span class="tx"><span class="tt" style="display:block">' + tt + '</span>' + (td ? '<span class="td" style="display:block">' + td + '</span>' : '') + '</span><b class="chev">›</b></button>';
  }
  function rowLink(href, ic, tt) {
    return '<a class="sRow nbLink" href="' + href + '" target="_blank" rel="noopener">' + ic +
      '<span class="tx"><span class="tt" style="display:block">' + tt + '</span></span><b class="chev">›</b></a>';
  }
  function docUrl(page) {
    var l = lang();
    return CFG.docsBase + page + '?lang=' + (l === 'zh' ? 'zh' : l);
  }
  function accountHtml() {
    var h = '<div id="nbAcc"><div class="sHd">' + L('acc') + '</div>';
    if (acct.user) {
      var prov = providerOf(acct.user);
      var who = acct.user.email || acct.user.displayName || (prov === 'google.com' ? L('viaGoogle') : L('viaApple'));
      var info = syncInfo();
      var at = info.uid === acct.user.uid ? info.at : 0;
      h += '<div class="sRow col"><div class="hd nbWho">' + (prov === 'google.com' ? setIc('google') : IC.user) +
        '<div class="tx"><div class="tt">' + L('signedIn') + ' · ' + (prov === 'google.com' ? L('viaGoogle') : L('viaApple')) + '</div>' +
        '<div class="td">' + escapeHtml(who) + '<br>' + L('lastSync', { t: escapeHtml(fmtTime(at)) }) + '</div></div></div></div>';
      h += rowBtn('upload', IC.cloudUp, L('upload'), L('uploadD'));
      h += rowBtn('download', IC.cloudDown, L('download'), L('downloadD'));
      h += rowBtn('signout', IC.out, L('signOut'), L('signOutD'));
    } else {
      var on = NATIVE && Auth ? ' nbOn' : '';
      var dis = on ? '' : ' aria-disabled="true"';
      h += '<button type="button" class="lBtn a' + on + '" data-nact="apple"' + dis + '>' + setIc('apple') + '<span class="lab">' + L('apple') + '</span>' + (on ? '' : '<span class="soon">App</span>') + '</button>';
      h += '<button type="button" class="lBtn g' + on + '" data-nact="google"' + dis + '>' + setIc('google') + '<span class="lab">' + L('google') + '</span>' + (on ? '' : '<span class="soon">App</span>') + '</button>';
      h += '<p class="setNote">' + L('note') + '</p>';
    }
    h += '<div class="sHd">' + L('purch') + '</div>';
    h += rowBtn('restore', IC.restore, L('restore'), L('restoreD', { n: escapeHtml(noAdsName()) }));
    h += '<div class="sHd">' + L('legal') + '</div>';
    h += rowLink(docUrl('privacy.html'), IC.doc, L('privacy'));
    h += rowLink(docUrl('terms.html'), IC.doc, L('terms'));
    h += rowLink(docUrl('support.html'), IC.help, L('support'));
    if (acct.user) h += rowBtn('delete', setIc('trash'), L('del'), L('delD'), 'danger');
    h += '<div class="saveMsg" id="nbMsg" role="status"></div></div>';
    return h;
  }

  var origRenderSettings = W.renderSettings;
  function injectAccount() {
    var body = el('setBody');
    if (!body || el('nbAcc')) return;
    var ver = body.querySelector('p.ver');
    var wrap = document.createElement('div');
    wrap.innerHTML = accountHtml();
    var node = wrap.firstChild;
    if (ver) body.insertBefore(node, ver); else body.appendChild(node);
  }
  function rerenderSettings() {
    var m = el('mSettings');
    if (m && m.classList.contains('show') && has('renderSettings')) {
      var keep = el('nbMsg') ? { t: el('nbMsg').textContent, c: el('nbMsg').className } : null;
      renderSettings();
      if (keep && el('nbMsg')) { el('nbMsg').textContent = keep.t; el('nbMsg').className = keep.c; }
    }
  }
  if (typeof origRenderSettings === 'function') {
    W.renderSettings = function () { var r = origRenderSettings.apply(this, arguments); try { injectAccount(); } catch (e) { log('inject failed', e); } return r; };
    var sb = el('setBody');
    if (sb) sb.addEventListener('click', function (e) {
      var b = e.target.closest && e.target.closest('[data-nact]');
      if (!b) return;
      var a = b.getAttribute('data-nact');
      if (a === 'apple' || a === 'google') {
        if (!(NATIVE && Auth)) { setNbMsg(L('appOnly'), false); return; }
        signIn(a === 'apple' ? 'apple.com' : 'google.com');
      } else if (a === 'upload') uploadNow(true);
      else if (a === 'download') loadFromCloud();
      else if (a === 'signout') signOut();
      else if (a === 'restore') restorePurchases();
      else if (a === 'delete') deleteAccount();
    });
  }


  /* ------------------------------------------------------------------ first-launch account popup (native only) */
  /* The game remembers "already asked" in localStorage.wabao_login (see isLoggedIn() in the game).
     First tap on 开始冒险 / Start in the app: Sign in with Apple · Sign in with Google · Play as Guest,
     then continue into the game exactly as before. Guest never needs a network. */
  var LOGIN_KEY = 'wabao_login';
  function loginDone() { try { return !!localStorage.getItem(LOGIN_KEY); } catch (e) { return false; } }
  function markLogin(how) { try { localStorage.setItem(LOGIN_KEY, how); } catch (e) {} }
  function buildLogin() {
    var m = el('nbLogin');
    if (!m) {
      m = document.createElement('div');
      m.className = 'modalBk'; m.id = 'nbLogin';
      m.innerHTML = '<div class="modal pzModal colModal setModal cfModal"><div class="pzFrame">' +
        '<div class="pzHead"><h2 id="nbLoginT"></h2></div><div class="pzWell" id="nbLoginBody"></div><div class="pzFoot"></div></div></div>';
      document.body.appendChild(m);
      m.addEventListener('click', function (e) {
        var b = e.target.closest && e.target.closest('[data-nlogin]');
        if (b) loginChoice(b.getAttribute('data-nlogin'));
      });
    }
    el('nbLoginT').textContent = L('loginT');
    el('nbLoginBody').innerHTML =
      '<button type="button" class="lBtn a nbOn" data-nlogin="apple">' + setIc('apple') + '<span class="lab">' + L('apple') + '</span></button>' +
      '<button type="button" class="lBtn g nbOn" data-nlogin="google">' + setIc('google') + '<span class="lab">' + L('google') + '</span></button>' +
      '<button type="button" class="mbtn woodBtn" data-nlogin="guest">' + L('guest') + '</button>';
    return m;
  }
  var loginBusy = false;
  function closeLogin() { var m = el('nbLogin'); if (m) m.classList.remove('show'); }
  function enterGame() { closeLogin(); try { if (has('beginAdventure')) beginAdventure(); } catch (e) { log('beginAdventure failed', e); } }
  function loginChoice(which) {
    if (loginBusy) return;
    if (which === 'guest') { markLogin('guest'); enterGame(); return; }
    if (!Auth) { toast(L('appOnly')); return; }
    loginBusy = true;
    signIn(which === 'apple' ? 'apple.com' : 'google.com').then(function (res) {
      if (!(res && acct.user)) { loginBusy = false; if (lastSignInErr === 'cancel') toast(L('loginCancel')); return null; }
      markLogin(which);
      closeLogin();
      // a cloud save that differs from this device is offered first (same flow as Settings); pressing
      // "Cancel" there just keeps this device's progress — the player then taps Start again, no popup.
      return Promise.resolve(reconcileP).then(function () {
        loginBusy = false;
        var c = el('mConfirm');
        if (!(c && c.classList.contains('show'))) enterGame();
      });
    }).catch(function () { loginBusy = false; });
  }
  function showLogin() {
    if (acct.user) { markLogin(providerOf(acct.user) === 'google.com' ? 'google' : 'apple'); enterGame(); return; }
    buildLogin();
    try { if (has('showModal')) showModal('nbLogin'); else el('nbLogin').classList.add('show'); } catch (e) { el('nbLogin').classList.add('show'); }
  }
  if (NATIVE && Auth) {
    document.addEventListener('click', function (e) {
      var b = e.target.closest && e.target.closest('#btnStartPlay');
      if (!b || loginDone()) return;
      e.stopImmediatePropagation(); e.preventDefault();
      showLogin();
    }, true);
  }

  /* ------------------------------------------------------------------ iOS gameplay patches
   * Kept here (not in v3) so `npm run sync:web` can recopy the game without losing them.
   *  - 敲敲小老鼠: ~1 in 5 pops is a kitten; tapping it fails like a time-out; ignoring it is fine
   *  - help text (ph.whack / hp.whack) warns about the kitten in zh / ja / en
   *  - interstitial after every 2 finished runs (clear or death); no-ads owners still see none
   */
  var WHACK_KITTEN_CHANCE = 0.2;
  var WHACK_KITTEN_HIT_MS = 450;

  function patchWhackHelpText() {
    if (!has('S_')) return;
    S_(
      'ph.whack',
      '小老鼠会从洞里冒出来，快点它把它敲回去。时间内敲够数量就能开门；点空太多次或时间到，机关就会触发。小心别敲到小猫，敲到就直接失败。',
      '穴から小さなネズミが顔を出すよ。すばやくタップして穴にもどそう。時間内に決まった数をたたけば扉が開く。空ぶりが多すぎたり時間切れになったりすると、しかけが作動する。子猫が出てきたらたたかないでね。たたいてしまうとその場で失敗だよ。',
      'Little mice pop out of the holes. Tap them fast to bonk them back in. Hit enough before time\'s up to open the door; too many misses or running out of time sets off the trap. Watch out — don\'t bonk the kitten, or you fail at once.'
    );
    S_(
      'hp.whack',
      '小老鼠会一只一只从洞里冒出来。|趁它露头时快点它，把它敲回去。|小心别敲到小猫，敲到就直接失败；不敲让它缩回去就没事。|在时间内敲够数量（看下面的提示）就开门。|点到空洞算一次失误；失误太多或时间到，机关就会触发。',
      '小さなネズミが1ぴきずつ穴から顔を出すよ。|顔を出しているうちにすばやくタップして、穴にもどそう。|子猫が出てきたらたたかないでね。たたいてしまうとその場で失敗になるよ。たたかずに引っこめれば大丈夫。|時間内に決まった数（下に表示）をたたけば扉が開く。|からっぽの穴をタップするとミス1回。ミスが多すぎたり時間切れになったりすると、しかけが作動する。',
      'Mice pop out of the holes one at a time.|Tap one quickly while it\'s up to bonk it back in.|Watch out — don\'t bonk the kitten. Hitting it fails the puzzle at once; letting it hide is fine.|Hit enough (shown below) before time\'s up to open the door.|Tapping an empty hole is a miss. Too many misses or running out of time sets off the trap.'
    );
    try {
      if (typeof PZ_HINT !== 'undefined' && PZ_HINT && has('T')) PZ_HINT.whack = T('ph.whack');
    } catch (e) {}
  }

  function injectWhackKittenCss() {
    if (document.getElementById('nbWhackKittenCss')) return;
    var st = document.createElement('style');
    st.id = 'nbWhackKittenCss';
    st.textContent =
      '.whackHole.kitten .knob{background-image:url("art/whack_cat_up.webp")}' +
      '.whackHole.kitten.hit .knob{background-image:url("art/whack_cat_hit.webp")}';
    document.head.appendChild(st);
  }

  /* ~1/5 chance, never twice in a row, and leave enough time to still hit `need` mice. */
  function whackDecideKitten(p, rnd) {
    if (!p || p.wasKitten) return false;
    var remaining = (p.need || 0) - (p.hits || 0);
    if (remaining <= 0) return false;
    var cycle = ((p.upMs || 1200) + (p.gapMs || 250)) / 1000;
    var timeLeft = (p.timeLeft != null) ? p.timeLeft : (p.timeLimit || 0);
    if (timeLeft < remaining * cycle + cycle) return false;
    var roll = (typeof rnd === 'function') ? rnd() : Math.random();
    return roll < WHACK_KITTEN_CHANCE;
  }

  function patchWhackKitten() {
    if (!has('paintWhack') || !has('whackNext') || !has('tapWhack')) return;
    injectWhackKittenCss();

    W.paintWhack = function () {
      var p = PZ && PZ.puzzle;
      if (!p) return;
      var holes = document.querySelectorAll('#pzBody .whackHole');
      for (var i = 0; i < holes.length; i++) {
        holes[i].classList.toggle('up', i === p.up);
        holes[i].classList.toggle('kitten', i === p.up && !!p.isKitten);
      }
      if (has('pzStatus')) pzStatus();
    };

    W.whackNext = function (delay) {
      if (!has('pzLater')) return;
      pzLater(function () {
        if (!PZ || PZ.closed) return;
        var p = PZ.puzzle;
        p.up = p.seq[p.at++ % p.seq.length];
        p.upToken = (p.upToken || 0) + 1;
        var tok = p.upToken;
        var decide = (W.NativeBridge && W.NativeBridge.whackDecideKitten) || whackDecideKitten;
        p.isKitten = !!decide(p, Math.random);
        p.wasKitten = !!p.isKitten;
        W.paintWhack();
        pzLater(function () {
          if (p.up >= 0 && p.upToken === tok) {
            p.up = -1;
            p.isKitten = false;
            W.paintWhack();
            W.whackNext(p.gapMs);
          }
        }, p.upMs);
      }, delay);
    };

    W.tapWhack = function (i, el) {
      if (has('pzBusy') && pzBusy()) return;
      if (!PZ || !PZ.puzzle) return;
      var p = PZ.puzzle;
      if (i === p.up) {
        if (p.isKitten) {
          p.up = -1;
          p.upToken = (p.upToken || 0) + 1;
          if (el) {
            el.classList.add('up', 'hit', 'kitten');
          }
          try { if (typeof sfx !== 'undefined' && sfx.hurt) sfx.hurt(); } catch (e) {}
          if (has('pzLater')) {
            pzLater(function () { if (PZ && !PZ.closed && has('pzLose')) pzLose(); }, WHACK_KITTEN_HIT_MS);
          } else if (has('pzLose')) {
            setTimeout(function () { if (PZ && !PZ.closed) pzLose(); }, WHACK_KITTEN_HIT_MS);
          }
          return;
        }
        p.hits++;
        p.up = -1;
        p.upToken++;
        p.isKitten = false;
        p.wasKitten = false;
        try { if (typeof sfx !== 'undefined' && sfx.dig) sfx.dig(); } catch (e) {}
        if (el) el.classList.add('hit');
        setTimeout(function () { if (el) el.classList.remove('hit'); }, 180);
        W.paintWhack();
        if (has('whackComplete') && whackComplete(p)) {
          if (has('pzWin')) pzWin();
        } else {
          W.whackNext(p.gapMs);
        }
      } else {
        p.misses++;
        try { if (typeof sfx !== 'undefined' && sfx.hurt) sfx.hurt(); } catch (e) {}
        if (el) el.classList.add('miss');
        setTimeout(function () { if (el) el.classList.remove('miss'); }, 300);
        if (has('pzStatus')) pzStatus();
        if (p.misses >= p.missLimit && has('pzLose')) pzLose();
      }
    };
  }

  function patchAdFrequency() {
    // Every finished run counts (endRun is already called from a clear and from finishDeath).
    W.forcedAdDue = function (runCount) { return runCount > 0 && runCount % 2 === 0; };
  }

  patchWhackHelpText();
  patchWhackKitten();
  patchAdFrequency();

  /* ------------------------------------------------------------------ App Store rating prompt (native only)
   * Store the first-launch calendar date locally. On a later day (day 2+), after a
   * finished run (shop is opening, interstitial already closed if one ran) or after
   * returning to the title (not the cold-launch title), request Apple's in-app review
   * once per marketing version. Apple also rate-limits this to about 3 times a year,
   * and the dialog does not appear in TestFlight.
   */
  var REVIEW_FIRST_KEY = 'wabao_review_first_ymd';
  var REVIEW_ASKED_KEY = 'wabao_review_asked_version';
  var REVIEW_VERSION_FALLBACK = '1.0.1';
  var reviewVersion = REVIEW_VERSION_FALLBACK;
  var reviewBusy = false;

  function reviewToday() {
    var d = new Date();
    var m = d.getMonth() + 1, day = d.getDate();
    return d.getFullYear() + '-' + (m < 10 ? '0' : '') + m + '-' + (day < 10 ? '0' : '') + day;
  }
  function reviewYesterday() {
    var d = new Date();
    d.setDate(d.getDate() - 1);
    var m = d.getMonth() + 1, day = d.getDate();
    return d.getFullYear() + '-' + (m < 10 ? '0' : '') + m + '-' + (day < 10 ? '0' : '') + day;
  }
  function reviewGet(k) { try { return localStorage.getItem(k); } catch (e) { return null; } }
  function reviewSet(k, v) { try { localStorage.setItem(k, v); } catch (e) {} }

  function recordFirstLaunch() {
    if (reviewGet(REVIEW_FIRST_KEY)) return reviewGet(REVIEW_FIRST_KEY);
    // Players who already finished a run in a previous install (e.g. 1.0.0) are
    // already past "first launch"; start their clock yesterday so a finished run
    // today can show the prompt. Brand-new players start today.
    var returning = false;
    try {
      var p = profile();
      returning = !!(p && ((p.runCount || 0) > 0 || (p.floor || 1) > 1));
    } catch (e) {}
    var ymd = returning ? reviewYesterday() : reviewToday();
    reviewSet(REVIEW_FIRST_KEY, ymd);
    return ymd;
  }

  function maybeAskReview(reason) {
    if (!NATIVE || !Store || typeof Store.requestReview !== 'function') {
      return Promise.resolve({ asked: false, reason: 'no-plugin' });
    }
    if (reviewBusy) return Promise.resolve({ asked: false, reason: 'busy' });
    var first = reviewGet(REVIEW_FIRST_KEY) || recordFirstLaunch();
    var today = reviewToday();
    if (!first || today <= first) {
      return Promise.resolve({ asked: false, reason: 'too-soon', first: first, today: today });
    }
    var ver = reviewVersion || REVIEW_VERSION_FALLBACK;
    if (reviewGet(REVIEW_ASKED_KEY) === ver) {
      return Promise.resolve({ asked: false, reason: 'already', version: ver });
    }
    reviewBusy = true;
    var pending;
    try {
      pending = Store.requestReview();
    } catch (e) {
      reviewBusy = false;
      log('requestReview failed', errText(e));
      return Promise.resolve({ asked: false, reason: 'error', error: errText(e) });
    }
    // Apple does not say whether the dialog actually appeared, so "once per
    // version" is counted at the moment we ask.
    reviewSet(REVIEW_ASKED_KEY, ver);
    reviewBusy = false;
    log('requestReview', reason, ver);
    return Promise.resolve(pending).then(function (res) {
      return { asked: true, reason: reason || 'endRun', version: ver, result: res };
    }).catch(function (e) {
      log('requestReview failed', errText(e));
      return { asked: true, reason: reason || 'endRun', version: ver, error: errText(e) };
    });
  }

  function patchReviewPrompt() {
    if (!NATIVE) return;
    recordFirstLaunch();
    if (Store && typeof Store.getAppVersion === 'function') {
      Promise.resolve(Store.getAppVersion()).then(function (info) {
        if (info && info.version) reviewVersion = String(info.version);
      }).catch(function () {});
    }
    if (has('endRun')) {
      var origEnd = W.endRun;
      W.endRun = function (cont) {
        origEnd(function () {
          try { if (typeof cont === 'function') cont(); } finally { maybeAskReview('endRun'); }
        });
      };
    }
    // The game already showed the title before this file ran. Later showStartScreen
    // calls are "back to the menu" and may prompt; the cold-launch title does not.
    if (has('showStartScreen')) {
      var origTitle = W.showStartScreen;
      W.showStartScreen = function () {
        origTitle.apply(this, arguments);
        maybeAskReview('title');
      };
    }
  }

  patchReviewPrompt();

  /* ------------------------------------------------------------------ start-up */
  W.NativeBridge = {
    native: NATIVE,
    restorePurchases: restorePurchases,
    get user() { return acct.user; },
    get adsReady() { return ads.ready; },
    get storePrice() { return storePrice; },
    uploadNow: function () { return uploadNow(true); },
    showLogin: showLogin,
    whackDecideKitten: whackDecideKitten,
    WHACK_KITTEN_CHANCE: WHACK_KITTEN_CHANCE,
    WHACK_KITTEN_HIT_MS: WHACK_KITTEN_HIT_MS,
    maybeAskReview: maybeAskReview,
    recordFirstLaunch: recordFirstLaunch,
    reviewToday: reviewToday,
    reviewYesterday: reviewYesterday,
    REVIEW_FIRST_KEY: REVIEW_FIRST_KEY,
    REVIEW_ASKED_KEY: REVIEW_ASKED_KEY,
    get reviewVersion() { return reviewVersion; }
  };

  if (NATIVE) {
    initStore().then(function () {
      initAuth();
      // Don't ask for tracking / load SDKs for players who own "no ads".
      var p = profile();
      if (!(p && p.noAds)) setTimeout(initAds, 1200);
    });
  }
  log('bridge ready (native=' + NATIVE + ')');
})();
