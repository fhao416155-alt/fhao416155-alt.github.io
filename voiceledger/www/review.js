/* App Store 好评弹窗（只在原生 App 里；网页上永远不会弹）
 *  - 第一次打开的那天 = 第 1 天（按手机本地日历日）。只在第 2、4、6 天各请求一次，其它天（1、3、5、7+）从不请求。
 *  - 在调用 requestReview 的那一刻就记下当天（苹果不告诉我们弹窗有没有真的出现）。
 *  - 被挡住（付费墙、设置、弹窗、录音、拍照、预算提示、App 在后台）就稍后同一天再试，不顺延到第二天。
 *  - 不在冷启动弹；只在「用户成功新记了一笔账」之后、界面稳定下来才试。示例数据、编辑、删除都不触发。
 *  - 只用自己的本地键：voiceLedger.review.first_ymd / voiceLedger.review.asked_days_v1
 */
(function (global) {
  'use strict';
  var FIRST_KEY = 'voiceLedger.review.first_ymd';
  var ASKED_KEY = 'voiceLedger.review.asked_days_v1';   // "2,4"
  var REVIEW_DAYS = [2, 4, 6];

  function ymd(d) {
    var m = d.getMonth() + 1, day = d.getDate();
    return d.getFullYear() + '-' + (m < 10 ? '0' : '') + m + '-' + (day < 10 ? '0' : '') + day;
  }
  // 第一次打开那天 = 第 1 天，次日 = 第 2 天 ……（只看日历日，不看小时）
  function dayNumber(first, today) {
    var f = /^(\d{4})-(\d{2})-(\d{2})$/.exec(first || ''), t = /^(\d{4})-(\d{2})-(\d{2})$/.exec(today || '');
    if (!f || !t) return 0;
    var df = Date.UTC(+f[1], +f[2] - 1, +f[3]), dt = Date.UTC(+t[1], +t[2] - 1, +t[3]);
    return Math.round((dt - df) / 86400000) + 1;
  }

  /* opts: storage{get,set}, native() -> 插件或 null, now() -> Date, isBlocked() -> 原因字符串或 '',
   *       setTimeout, delayMs(默认 1200), retryMs(默认 1500), retryMax(默认 14 次) */
  function create(opts) {
    var st = opts.storage;
    var getNative = opts.native || function () { return null; };
    var now = opts.now || function () { return new Date(); };
    var isBlocked = opts.isBlocked || function () { return ''; };
    var later = opts.setTimeout || setTimeout;
    var delayMs = opts.delayMs == null ? 1200 : opts.delayMs;
    var retryMs = opts.retryMs == null ? 1500 : opts.retryMs;
    var retryMax = opts.retryMax == null ? 14 : opts.retryMax;
    var busy = false, scheduleToken = 0;

    function asked() {
      return (st.get(ASKED_KEY) || '').split(',').map(function (x) { return parseInt(x, 10); }).filter(function (x) { return x > 0; });
    }
    // App 启动时调用一次：第一次打开 = 今天（默认；不回溯）
    function recordFirstLaunch() {
      var have = st.get(FIRST_KEY);
      if (have && /^\d{4}-\d{2}-\d{2}$/.test(have)) return have;
      var t = ymd(now());
      st.set(FIRST_KEY, t);
      return t;
    }
    function maybeAsk(reason) {
      var plugin = getNative();
      if (!plugin || typeof plugin.requestReview !== 'function') return Promise.resolve({ asked: false, reason: 'no-plugin' });
      if (busy) return Promise.resolve({ asked: false, reason: 'busy' });
      var first = st.get(FIRST_KEY) || recordFirstLaunch();
      var today = ymd(now());
      var dayNo = dayNumber(first, today);
      if (REVIEW_DAYS.indexOf(dayNo) < 0) return Promise.resolve({ asked: false, reason: dayNo < 2 ? 'too-soon' : 'not-a-review-day', day: dayNo });
      if (asked().indexOf(dayNo) >= 0) return Promise.resolve({ asked: false, reason: 'already', day: dayNo });
      var why = isBlocked();
      if (why) return Promise.resolve({ asked: false, reason: 'blocked', blocked: why, day: dayNo });
      busy = true;
      var pending;
      try { pending = plugin.requestReview(); } catch (e) { busy = false; return Promise.resolve({ asked: false, reason: 'error', day: dayNo }); }
      // 苹果不说弹窗有没有出现：调用的这一刻就记下这一天
      var done = asked(); done.push(dayNo);
      st.set(ASKED_KEY, done.join(','));
      busy = false;
      return Promise.resolve(pending).then(function (res) { return { asked: true, reason: reason || 'add', day: dayNo, result: res }; },
        function (e) { return { asked: true, reason: reason || 'add', day: dayNo, error: String(e && e.message || e) }; });
    }
    // 新记一笔成功之后调用：等界面稳定，再检查一次；被挡就同一天里稍后重试
    function afterAdd() {
      var token = ++scheduleToken;
      var startDay = ymd(now());
      var tries = 0;
      function attempt() {
        if (token !== scheduleToken) return;                 // 又记了一笔：由最新那次接手
        if (ymd(now()) !== startDay) return;                 // 跨天了：不顺延
        maybeAsk('add').then(function (r) {
          if (r.reason === 'blocked' && ++tries <= retryMax) later(attempt, retryMs);
        });
      }
      later(attempt, delayMs);
    }
    return { maybeAsk: maybeAsk, afterAdd: afterAdd, recordFirstLaunch: recordFirstLaunch, asked: asked };
  }

  var api = { create: create, dayNumber: dayNumber, ymd: ymd, REVIEW_DAYS: REVIEW_DAYS, FIRST_KEY: FIRST_KEY, ASKED_KEY: ASKED_KEY };
  if (typeof module !== 'undefined' && module.exports) module.exports = api; else global.LedgerReview = api;
})(typeof window !== 'undefined' ? window : this);
