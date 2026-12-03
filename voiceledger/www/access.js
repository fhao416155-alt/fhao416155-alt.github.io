/* 订阅状态机 · 纯逻辑（可在 node 里测试）
 *  商品：自动续期订阅 com.fhao.voiceledger.premium.monthly（新用户 3 天免费试用 = StoreKit 的 introductory offer）
 *  - 真相来自 StoreKit 2（Transaction.currentEntitlements + Product.SubscriptionInfo.status），本地只缓存「到期时间」，让离线也能用
 *  - 状态：none（从没订阅）· trial（免费试用中）· active（订阅中）· cancelled（已取消续订，但还没到期）· grace（扣款宽限期）
 *          · retry（扣款失败重试中，未宽限）· expired（已到期 / 已退款）
 *  - 解锁 = trial / active / cancelled / grace；其余状态「新增账目」上锁（查看旧账、统计、预算照常）
 *  - 防回拨：记录「见过的最大时间」maxSeen，到期判断用 max(现在, maxSeen)
 *  - 调试开关（localStorage，默认关）：只能强制「上锁」来测试付费墙，不能解锁
 */
(function (global) {
  'use strict';
  var HOUR = 3600 * 1000, DAY = 24 * HOUR;
  var PRODUCT_ID = 'com.fhao.voiceledger.premium.monthly';
  var K_ACCESS = 'voiceLedger.access.v1';      // {sub: {...}|null, m: maxSeen}
  var K_DEBUG = 'voiceLedger.debugExpire.v1';  // '1' = 调试：强制上锁
  var OPEN = { trial: 1, active: 1, cancelled: 1, grace: 1 };

  function parse(s) {
    try {
      var o = JSON.parse(s);
      if (o && typeof o === 'object') return { sub: (o.sub && typeof o.sub === 'object') ? o.sub : null, m: (typeof o.m === 'number' && isFinite(o.m)) ? o.m : 0 };
    } catch (e) {}
    return null;
  }
  function untilOf(sub) { return Math.max(+sub.exp || 0, +sub.grace || 0); }

  /* opts: { now, local:{get,set,remove}, keychain:{get(k)->Promise, set(k,v)->Promise}|null, store:{entitlement(id)->Promise<info>}|null }
   * info（来自原生）: { entitled, state:'none'|'subscribed'|'grace'|'retry'|'expired'|'revoked', expiresAt(ms), graceUntil(ms), isTrial, willRenew } */
  function create(opts) {
    var now = opts.now || function () { return Date.now(); };
    var local = opts.local, keychain = opts.keychain || null, store = opts.store || null;
    var st = { sub: null, maxSeen: 0, ready: false };
    var lastPersist = 0;

    function payload() { return JSON.stringify({ sub: st.sub, m: st.maxSeen }); }
    function persist(force, localOnly) {
      var t = now();
      if (!force && t - lastPersist < 60 * 1000) return Promise.resolve();
      lastPersist = t;
      var v = payload();
      try { local.set(K_ACCESS, v); } catch (e) {}
      if (keychain && !localOnly) return Promise.resolve().then(function () { return keychain.set(K_ACCESS, v); }).catch(function () {});
      return Promise.resolve();
    }
    function merge(a) {
      if (!a) return;
      if (a.m > st.maxSeen) st.maxSeen = a.m;
      if (a.sub && (!st.sub || untilOf(a.sub) > untilOf(st.sub))) st.sub = a.sub;
    }
    function initSync() {
      merge(parse(local.get(K_ACCESS)));
      var t = now(); if (t > st.maxSeen) st.maxSeen = t;
      persist(true, true);
      return api;
    }
    // StoreKit 返回的信息 → 本地缓存。state 'none' = StoreKit 没有任何记录：保留缓存（刚重装 / 离线时 StoreKit 可能暂时是空的）
    function apply(info) {
      if (!info) return Promise.resolve();
      var s = info.state;
      if (s && s !== 'none') {
        st.sub = { exp: +info.expiresAt || 0, grace: +info.graceUntil || 0, trial: !!info.isTrial, renew: info.willRenew !== false, state: s };
        if (s === 'revoked' || s === 'expired' || s === 'retry') st.sub.entitled = false;
      } else if (info.entitled === true) {
        st.sub = { exp: +info.expiresAt || 0, grace: 0, trial: !!info.isTrial, renew: info.willRenew !== false, state: 'subscribed' };
      }
      return persist(true);
    }
    function sync() {
      var p = Promise.resolve();
      if (keychain) p = Promise.resolve().then(function () { return keychain.get(K_ACCESS); }).then(function (v) { merge(parse(v)); }, function () {});
      return p.then(function () {
        var t = now(); if (t > st.maxSeen) st.maxSeen = t;
        return persist(true);
      }).then(function () {
        if (!store || !store.entitlement) return null;
        return Promise.resolve().then(function () { return store.entitlement(PRODUCT_ID); }).then(function (r) { return apply(r); }, function () {});
      }).then(function () { st.ready = true; return api; });
    }
    function tick() { var t = now(); if (t > st.maxSeen) { st.maxSeen = t; persist(false); } }

    function status() {
      tick();
      var eff = Math.max(now(), st.maxSeen);
      var sub = st.sub, state = 'none', left = 0;
      if (sub) {
        var until = untilOf(sub);
        var live = sub.state !== 'revoked' && sub.state !== 'expired' && sub.state !== 'retry' && until > eff;
        left = live ? until - eff : 0;
        if (live) {
          if (sub.state === 'grace' || (+sub.exp <= eff && +sub.grace > eff)) state = 'grace';
          else if (sub.trial) state = sub.renew === false ? 'cancelled' : 'trial';
          else state = sub.renew === false ? 'cancelled' : 'active';
          if (state === 'trial' && sub.renew === false) state = 'cancelled';
        } else state = sub.state === 'retry' ? 'retry' : 'expired';
      }
      var debug = local.get(K_DEBUG) === '1';
      var locked = !OPEN[state] || debug;
      if (debug) left = 0;
      return { state: debug ? (state === 'none' ? 'none' : 'expired') : state, realState: state, locked: locked, debug: debug,
        msLeft: left, days: Math.floor(left / DAY), hours: Math.floor((left % DAY) / HOUR), minutes: Math.floor((left % HOUR) / 60000),
        isTrial: !!(sub && sub.trial), renew: sub ? sub.renew !== false : false, maxSeen: st.maxSeen };
    }
    function canAdd() { return !status().locked; }
    function revoke() { if (st.sub) st.sub.state = 'revoked'; return persist(true); }
    function setDebugExpire(on) { try { if (on) local.set(K_DEBUG, '1'); else local.remove(K_DEBUG); } catch (e) {} }

    var api = { initSync: initSync, sync: sync, apply: apply, status: status, canAdd: canAdd, revoke: revoke, setDebugExpire: setDebugExpire,
      isReady: function () { return st.ready; }, _state: st };
    return api;
  }

  var out = { create: create, HOUR: HOUR, DAY: DAY, PRODUCT_ID: PRODUCT_ID, KEYS: { ACCESS: K_ACCESS, DEBUG: K_DEBUG } };
  global.LedgerAccess = out;
  if (typeof module !== 'undefined' && module.exports) module.exports = out;
})(typeof window !== 'undefined' ? window : globalThis);
