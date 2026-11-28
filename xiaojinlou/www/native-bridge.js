/*!
 * native-bridge.js — 宵禁楼 / Curfew Tower · Night Shrine (iOS, Capacitor 8)
 *
 * Loaded by www/index.html AFTER the game's scripts (scripts/sync-web.mjs adds the tag).
 * Forked from 喵喵寻宝记's bridge. The game already exposes the integration points:
 *   window.XJ_HOOKS = { purchase, restore, price, gcSubmit, gcShow }   (filled here)
 *   window.XJ.Ads.provider = { rewarded, interstitial }                 (replaced here by AdMob)
 *   window.XJ.Iap.grant / revoke / onPrices                             (entitlement sync)
 *
 *   StoreKit 2 (NativeStoreKit): 3 non-consumables, prices from displayPrice, Restore Purchases
 *   AdMob (@capacitor-community/admob): rewarded + interstitial; Google test ads on TestFlight/Xcode
 *   Game Center (NativeGameCenter): quiet sign-in at launch, leaderboard 「最长存活」
 *
 * On the web (no Capacitor) nothing is replaced; the game keeps its own fallbacks.
 */
(function () {
  'use strict';

  var CFG = {
    products: {
      noads: 'com.fhao.xiaojinlou.noads',              // 永久免广告  ¥1,000
      skin_yukata: 'com.fhao.xiaojinlou.skin_yukata',  // 夏祭·浴衣  ¥240
      skin_fox: 'com.fhao.xiaojinlou.skin_fox'         // 狐面·夜行  ¥240
    },
    leaderboardId: 'xiaojinlou.longest_survival',      // 「最长存活」 Elapsed Time (seconds), High→Low
    admob: {
      // ⚠️ PLACEHOLDERS — 宵禁楼 has no AdMob ad units yet. Replace both with the real unit IDs
      // (AdMob → Apps → 宵禁楼 → Ad units) AND set GADApplicationIdentifier in ios/App/App/Info.plist.
      // While these still contain "XXXX", App Store (production) builds show NO ads at all
      // (rewarded rewards are granted directly); TestFlight / Xcode builds always use Google's test ads.
      rewarded: 'ca-app-pub-XXXXXXXXXXXXXXXX/XXXXXXXXXX',
      interstitial: 'ca-app-pub-XXXXXXXXXXXXXXXX/XXXXXXXXXX'
    },
    admobTest: { // Google's official sample units (always safe to load)
      rewarded: 'ca-app-pub-3940256099942544/1712485313',
      interstitial: 'ca-app-pub-3940256099942544/4411468910'
    }
  };

  var W = window;
  var Cap = W.Capacitor;
  var NATIVE = !!(Cap && typeof Cap.isNativePlatform === 'function' && Cap.isNativePlatform());
  function plug(name) { return NATIVE ? ((Cap.Plugins && Cap.Plugins[name]) || null) : null; }
  var AdMob = plug('AdMob');
  var Store = plug('NativeStoreKit');
  var GC = plug('NativeGameCenter');

  function log() { try { console.log.apply(console, ['[native]'].concat([].slice.call(arguments))); } catch (e) {} }
  function errText(e) { return (e && (e.message || e.errorMessage || e.code)) || String(e || ''); }
  function isCancel(e) { return /cancel|aborted/i.test(errText(e) + ' ' + ((e && e.code) || '')); }
  function XJ() { return W.XJ || null; }
  function S() { try { return W.XJ && W.XJ.S ? W.XJ.S() : null; } catch (e) { return null; } }
  function noAds() { var s = S(); return !!(s && s.iap && s.iap.full); }
  function skuOf(pid) { for (var k in CFG.products) if (CFG.products[k] === pid) return k; return null; }
  function audio(on) { try { if (typeof W.audioSetSuspended === 'function') W.audioSetSuspended(!!on || !!document.hidden); } catch (e) {} }

  document.documentElement.classList.add(NATIVE ? 'nb-native' : 'nb-web');
  if (!NATIVE) return;

  var H = W.XJ_HOOKS = W.XJ_HOOKS || {};

  /* ------------------------------------------------------------------ StoreKit 2 */
  var prices = {};
  if (Store) {
    H.price = function (sku) { return prices[sku] || null; };
    H.purchase = function (sku) {
      var pid = CFG.products[sku];
      if (!pid) return Promise.resolve('fail');
      return Store.purchase({ productId: pid }).then(function (r) {
        if (r && r.purchased) return 'ok';
        if (r && r.pending) return 'pending';
        return 'cancel';
      }, function (e) { log('purchase failed', errText(e)); return isCancel(e) ? 'cancel' : 'fail'; });
    };
    H.restore = function () {
      return Store.restore().then(function (r) {
        var list = ((r && r.productIds) || []).map(skuOf).filter(Boolean);
        if (!list.length && r && r.synced === false) throw new Error('sync failed');
        return list;
      });
    };
  }
  function refreshPrices() {
    if (!Store) return Promise.resolve();
    var ids = Object.keys(CFG.products).map(function (k) { return CFG.products[k]; });
    return Store.getProducts({ productIds: ids }).then(function (r) {
      var changed = false;
      ((r && r.products) || []).forEach(function (p) {
        var sku = skuOf(p.productId);
        if (sku && p.displayPrice && prices[sku] !== p.displayPrice) { prices[sku] = p.displayPrice; changed = true; }
      });
      if (changed) { try { XJ().Iap.onPrices(); } catch (e) {} }
    }).catch(function (e) { log('getProducts failed', errText(e)); });
  }
  function syncEntitlements() {
    if (!Store) return Promise.resolve();
    return Store.entitlements().then(function (r) {
      ((r && r.productIds) || []).forEach(function (pid) { var sku = skuOf(pid); if (sku) try { XJ().Iap.grant(sku, true); } catch (e) {} });
    }).catch(function (e) { log('entitlements failed', errText(e)); });
  }
  function initStore() {
    if (!Store) return Promise.resolve();
    try {
      Store.addListener('entitlementChanged', function (d) {
        var sku = d && skuOf(d.productId); if (!sku) return;
        try { if (d.active) XJ().Iap.grant(sku, false); else if (d.revoked) XJ().Iap.revoke(sku); } catch (e) {}
      });
    } catch (e) {}
    refreshPrices();
    document.addEventListener('visibilitychange', function () { if (!document.hidden) refreshPrices(); });
    return syncEntitlements();
  }

  /* ------------------------------------------------------------------ AdMob */
  var ads = { ready: false, testing: true, enabled: true, rewardedLoaded: false, interLoaded: false, busy: false, initP: null };
  var adWait = { rewarded: null, interstitial: null };
  function isPlaceholder(id) { return !id || /X{4}/.test(id); }
  function unit(kind) { return ads.testing ? CFG.admobTest[kind] : CFG.admob[kind]; }
  function adOpts(kind) { return { adId: unit(kind), isTesting: ads.testing }; }
  function loadRewarded() {
    if (!ads.ready || ads.rewardedLoaded) return Promise.resolve(ads.rewardedLoaded);
    return AdMob.prepareRewardVideoAd(adOpts('rewarded')).then(function () { ads.rewardedLoaded = true; return true; })
      .catch(function (e) { ads.rewardedLoaded = false; log('rewarded load failed', errText(e)); return false; });
  }
  function loadInterstitial() {
    if (!ads.ready || ads.interLoaded) return Promise.resolve(ads.interLoaded);
    return AdMob.prepareInterstitial(adOpts('interstitial')).then(function () { ads.interLoaded = true; return true; })
      .catch(function (e) { ads.interLoaded = false; log('interstitial load failed', errText(e)); return false; });
  }
  function preloadAds() { if (ads.ready && !noAds()) { loadRewarded(); loadInterstitial(); } }
  function initAds() {
    if (!AdMob) return Promise.resolve();
    if (ads.initP) return ads.initP;
    var envP = Store && Store.getEnvironment ? Store.getEnvironment().catch(function () { return { environment: 'production' }; }) : Promise.resolve({ environment: 'production' });
    ads.initP = envP.then(function (env) {
      // TestFlight / Xcode builds use Google's test ads so you never click your own live ads.
      ads.testing = !env || env.environment !== 'production';
      if (!ads.testing && (isPlaceholder(CFG.admob.rewarded) || isPlaceholder(CFG.admob.interstitial))) {
        ads.enabled = false; log('AdMob production unit IDs are placeholders — ads disabled');
        throw new Error('ads disabled');
      }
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
      // 3) Start the SDK (content rating fits a 9+/12+ age rating)
      return AdMob.initialize({ maxAdContentRating: 'ParentalGuidance', tagForChildDirectedTreatment: false, tagForUnderAgeOfConsent: false });
    }).then(function () {
      ads.ready = true;
      log('AdMob ready (testing=' + ads.testing + ')');
      preloadAds();
    }).catch(function (e) { log('AdMob init skipped/failed', errText(e)); });
    return ads.initP;
  }

  function showRewarded() {
    return new Promise(function (resolve) {
      if (noAds() || !ads.enabled || !ads.ready || ads.busy) { resolve('ok'); return; } // never block the player
      var go = function () {
        if (!ads.rewardedLoaded) { resolve('ok'); return; } // no fill / offline: grant anyway
        ads.busy = true; ads.rewardedLoaded = false;
        var earned = false, done = false;
        var finish = function () {
          if (done) return; done = true; ads.busy = false; audio(false);
          setTimeout(function () { resolve(earned ? 'ok' : 'skipped'); loadRewarded(); }, 60);
        };
        adWait.rewarded = function (why) { if (why === 'failed') earned = true; finish(); };
        audio(true);
        AdMob.showRewardVideoAd().then(function () { earned = true; })
          .catch(function (e) {
            if (String((e && e.code) || '') === 'REWARDED_AD_CANCELLED') return; // Dismissed event follows
            earned = true; adWait.rewarded = null; finish();
          });
      };
      if (ads.rewardedLoaded) go(); else loadRewarded().then(go);
    });
  }
  function showInterstitial() {
    return new Promise(function (resolve) {
      if (noAds() || !ads.enabled || !ads.ready || ads.busy) { resolve('skipped'); return; }
      if (!ads.interLoaded) { resolve('skipped'); loadInterstitial(); return; }
      ads.busy = true; ads.interLoaded = false;
      var done = false;
      var finish = function () { if (done) return; done = true; ads.busy = false; audio(false); setTimeout(function () { resolve('ok'); loadInterstitial(); }, 60); };
      adWait.interstitial = finish;
      audio(true);
      AdMob.showInterstitial().catch(function () { adWait.interstitial = null; finish(); });
    });
  }
  if (AdMob && XJ() && XJ().Ads) {
    XJ().Ads.provider = {
      name: 'admob',
      rewarded: function () { return showRewarded(); },
      interstitial: function () { return showInterstitial(); }
    };
  }

  /* ------------------------------------------------------------------ Game Center */
  var gcAuthed = false;
  function gcAuth() {
    if (!GC) return Promise.resolve(false);
    return GC.authenticate().then(function (r) { gcAuthed = !!(r && r.authenticated); return gcAuthed; })
      .catch(function () { return false; });
  }
  if (GC) {
    H.gcSubmit = function (sec) {
      sec = Math.floor(+sec || 0); if (sec <= 0) return Promise.resolve(false);
      var send = function () { return GC.submitScore({ leaderboardId: CFG.leaderboardId, score: sec }).then(function (r) { return !!(r && r.submitted); }).catch(function () { return false; }); };
      return gcAuthed ? send() : gcAuth().then(function (ok) { return ok ? send() : false; });
    };
    H.gcShow = function () {
      return GC.showLeaderboard({ leaderboardId: CFG.leaderboardId }).then(function (r) {
        if (r && r.shown) { if (!r.signIn) gcAuthed = true; return true; }
        return false;
      }).catch(function () { return false; });
    };
  }

  /* ------------------------------------------------------------------ boot */
  function boot() {
    initStore().then(function () {
      if (GC) gcAuth().then(function (ok) { if (ok && W.XJ_GC) try { W.XJ_GC.submit(0); } catch (e) {} }); // quiet sign-in, push the stored best
      return initAds();
    });
  }
  if (document.readyState === 'complete') setTimeout(boot, 300);
  else W.addEventListener('load', function () { setTimeout(boot, 300); });

  W.__nativeBridge = { CFG: CFG, ads: ads, prices: prices, refreshPrices: refreshPrices, syncEntitlements: syncEntitlements };
})();
