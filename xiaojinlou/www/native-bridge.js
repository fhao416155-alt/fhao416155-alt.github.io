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
 *   Rating prompt (NativeStoreKit.requestReview): day 2+, once per version, after a finished night / back at the menu
 *
 * On the web (no Capacitor) nothing is replaced; the game keeps its own fallbacks.
 */
(function () {
  'use strict';

  var CFG = {
    products: {
      noads: 'com.fhao.xiaojinlou.noads',              // 永久免广告  ¥1,000
      skin_yukata: 'com.fhao.xiaojinlou.skin_yukata',  // 夏祭·浴衣  ¥480
      skin_fox: 'com.fhao.xiaojinlou.skin_fox'         // 狐面·夜行  ¥480
    },
    leaderboardId: 'xiaojinlou.longest_survival',      // 「最长存活」 Elapsed Time (seconds), High→Low
    admob: {
      // Production units (AdMob iOS app ca-app-pub-4639269024657899~8349657404).
      // TestFlight / Xcode builds always use CFG.admobTest (Google sample units) so
      // you never click your own live ads. See ads.testing below.
      rewarded: 'ca-app-pub-4639269024657899/9255544966',
      interstitial: 'ca-app-pub-4639269024657899/3488212963'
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

  /* ------------------------------------------------------------------ App Store rating prompt (native only)
   * 1.0.2: the first-launch calendar date is stored locally. The prompt is attempted on calendar
   * day 2, day 4 and day 6 counted from first launch (day 1 = first launch day; never day 3, 5, 7+).
   * An attempt only happens once a night has finished (result screen) or the player returns to the
   * menu from a result screen. Never during a night, never on the cold-launch menu, never while an
   * ad is up (the interstitial wins; the attempt is retried later the SAME day, never carried to
   * the next day). Each day is recorded when it is actually asked (REVIEW_DAYS_KEY, e.g. "2,4").
   * The 1.0.1 once-per-version key (xj_review_asked_version) is no longer read, so it cannot block
   * day 4 / day 6. Apple cannot tell us whether the player already rated, so all three days are
   * attempted; Apple itself limits/suppresses the dialog (about 3 a year, never in TestFlight).
   * Wrapper layer only: the game's own functions are called unchanged.
   */
  var REVIEW_FIRST_KEY = 'xj_review_first_ymd';
  var REVIEW_ASKED_KEY = 'xj_review_asked_version';   // legacy 1.0.1 marker: kept only for reference, ignored
  var REVIEW_DAYS_KEY = 'xj_review_asked_days_v102';  // 1.0.2: comma list of day numbers already asked
  var REVIEW_DAYS = [2, 4, 6];
  var REVIEW_VERSION_FALLBACK = '1.0.2';
  var reviewVersion = REVIEW_VERSION_FALLBACK;
  var reviewBusy = false;

  function reviewYmd(d) {
    var m = d.getMonth() + 1, day = d.getDate();
    return d.getFullYear() + '-' + (m < 10 ? '0' : '') + m + '-' + (day < 10 ? '0' : '') + day;
  }
  function reviewToday() { return reviewYmd(new Date()); }
  function reviewYesterday() { var d = new Date(); d.setDate(d.getDate() - 1); return reviewYmd(d); }
  function reviewGet(k) { try { return localStorage.getItem(k); } catch (e) { return null; } }
  function reviewSet(k, v) { try { localStorage.setItem(k, v); } catch (e) {} }
  // calendar day number since first launch: first-launch day = 1, next calendar day = 2, ...
  function reviewDayNumber(first, today) {
    var f = /^(\d{4})-(\d{2})-(\d{2})$/.exec(first || ''), t = /^(\d{4})-(\d{2})-(\d{2})$/.exec(today || '');
    if (!f || !t) return 0;
    var df = Date.UTC(+f[1], +f[2] - 1, +f[3]), dt = Date.UTC(+t[1], +t[2] - 1, +t[3]);
    return Math.round((dt - df) / 86400000) + 1;
  }
  function reviewAskedDays() {
    return (reviewGet(REVIEW_DAYS_KEY) || '').split(',').map(function (x) { return parseInt(x, 10); }).filter(function (x) { return x > 0; });
  }

  function recordFirstLaunch() {
    var have = reviewGet(REVIEW_FIRST_KEY);
    if (have) return have;
    // Players who already finished a night in 1.0.0 are past "first launch": start their clock
    // yesterday so the next finished night can show the prompt. Brand-new players start today.
    var returning = false;
    try {
      var s = S();
      returning = !!(s && s.stats && (s.stats.runs || 0) > 0);
      if (!returning) returning = (parseInt(reviewGet('xj_match_ad_count_v1'), 10) || 0) > 0;
    } catch (e) {}
    var ymd = returning ? reviewYesterday() : reviewToday();
    reviewSet(REVIEW_FIRST_KEY, ymd);
    return ymd;
  }

  function overlayUp() {
    // an ad on screen means: not now
    try {
      if (document.querySelector('.xj-ad')) return true;
    } catch (e) {}
    return false;
  }

  function maybeAskReview(reason) {
    if (!NATIVE || !Store || typeof Store.requestReview !== 'function') {
      return Promise.resolve({ asked: false, reason: 'no-plugin' });
    }
    if (reviewBusy) return Promise.resolve({ asked: false, reason: 'busy' });
    var first = reviewGet(REVIEW_FIRST_KEY) || recordFirstLaunch();
    var today = reviewToday();
    var dayNo = reviewDayNumber(first, today);
    if (REVIEW_DAYS.indexOf(dayNo) < 0) {
      return Promise.resolve({ asked: false, reason: dayNo < 2 ? 'too-soon' : 'not-a-review-day', first: first, today: today, day: dayNo });
    }
    var ver = reviewVersion || REVIEW_VERSION_FALLBACK;
    if (reviewAskedDays().indexOf(dayNo) >= 0) {
      return Promise.resolve({ asked: false, reason: 'already', day: dayNo, version: ver });
    }
    if (overlayUp()) return Promise.resolve({ asked: false, reason: 'ad-showing' });
    reviewBusy = true;
    var pending;
    try {
      pending = Store.requestReview();
    } catch (e) {
      reviewBusy = false;
      log('requestReview failed', errText(e));
      return Promise.resolve({ asked: false, reason: 'error', error: errText(e) });
    }
    // Apple does not say whether the dialog actually appeared, so the day is counted at the
    // moment we ask.
    var done = reviewAskedDays(); done.push(dayNo);
    reviewSet(REVIEW_DAYS_KEY, done.join(','));
    reviewBusy = false;
    log('requestReview', reason, ver, 'day', dayNo);
    return Promise.resolve(pending).then(function (res) {
      return { asked: true, reason: reason || 'result', version: ver, day: dayNo, result: res };
    }).catch(function (e) {
      log('requestReview failed', errText(e));
      return { asked: true, reason: reason || 'result', version: ver, day: dayNo, error: errText(e) };
    });
  }

  function gameState() { try { return W.__game && W.__game.getState ? W.__game.getState() : null; } catch (e) { return null; } }
  function resultPhase() { var st = gameState(); return !!(st && (st.phase === 'win' || st.phase === 'lose')); }
  function resultShown() { var o = document.getElementById('overlay'); return !!(o && o.classList.contains('show')); }
  function atMenu() { try { return !!(W.__game && W.__game.atMenu); } catch (e) { return false; } }

  var reviewTimer = null;
  function reviewLater(ms, check, reason) {
    if (reviewTimer) { clearTimeout(reviewTimer); reviewTimer = null; }
    reviewTimer = setTimeout(function () {
      reviewTimer = null;
      if (check()) maybeAskReview(reason);
    }, ms);
  }
  // After leaving a result screen the interstitial (if due) runs first, then the menu opens.
  // Poll until the player is at the menu with nothing else on top, then ask once.
  function reviewWhenMenu(deadlineMs) {
    var t0 = Date.now();
    (function poll() {
      if (Date.now() - t0 > deadlineMs) return;
      if (atMenu() && !overlayUp() && !document.hidden) { reviewLater(1200, function () { return atMenu() && !overlayUp() && !document.hidden; }, 'menu'); return; }
      setTimeout(poll, 400);
    })();
  }

  function patchReviewPrompt() {
    if (!NATIVE) return;
    recordFirstLaunch();
    if (Store && typeof Store.getAppVersion === 'function') {
      Promise.resolve(Store.getAppVersion()).then(function (info) {
        if (info && info.version) reviewVersion = String(info.version);
      }).catch(function () {});
    }
    // 1) A night just finished (result screen). Only if no interstitial is due when leaving
    //    (otherwise the ad would collide with the dialog); that case asks at the menu instead.
    //    Detected by watching the game phase (works however the game ends the night).
    var lastPhase = null;
    setInterval(function () {
      var st = gameState(), ph = st && st.phase;
      if (ph === lastPhase) return;
      var prev = lastPhase; lastPhase = ph;
      if ((ph === 'win' || ph === 'lose') && prev !== 'win' && prev !== 'lose' && prev !== null) {
        var due = false;
        try { var sx = S(); due = !!(W.XJMatchAd && W.XJMatchAd.pending()) && !(sx && sx.iap && (sx.iap.noInter || sx.iap.full)); } catch (e) {}
        if (!due) reviewLater(2500, function () { return resultPhase() && resultShown() && !overlayUp() && !document.hidden; }, 'result');
      }
    }, 400);
    // 2) Back to the menu from a result screen (after any interstitial). Leaving mid-night via
    //    the pause menu is quitting, not finishing: no prompt.
    if (typeof W.goToMenu === 'function') {
      var origMenu = W.goToMenu;
      W.goToMenu = function () {
        var fromResult = resultPhase() && resultShown();
        var r = origMenu.apply(this, arguments);
        if (fromResult) reviewWhenMenu(90000);
        return r;
      };
    }
  }

  patchReviewPrompt();

  /* ------------------------------------------------------------------ boot */
  function boot() {
    initStore().then(function () {
      if (GC) gcAuth().then(function (ok) { if (ok && W.XJ_GC) try { W.XJ_GC.submit(0); } catch (e) {} }); // quiet sign-in, push the stored best
      return initAds();
    });
  }
  if (document.readyState === 'complete') setTimeout(boot, 300);
  else W.addEventListener('load', function () { setTimeout(boot, 300); });

  W.__nativeBridge = { CFG: CFG, ads: ads, prices: prices, refreshPrices: refreshPrices, syncEntitlements: syncEntitlements,
    maybeAskReview: maybeAskReview, recordFirstLaunch: recordFirstLaunch, reviewToday: reviewToday, reviewYesterday: reviewYesterday,
    REVIEW_FIRST_KEY: REVIEW_FIRST_KEY, REVIEW_ASKED_KEY: REVIEW_ASKED_KEY, REVIEW_DAYS_KEY: REVIEW_DAYS_KEY, reviewDayNumber: reviewDayNumber, get reviewVersion() { return reviewVersion; } };
})();
