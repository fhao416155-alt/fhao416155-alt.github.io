'use strict';
// 好评弹窗：第 2/4/6 天；假日期 + 假插件
const fs = require('fs'), path = require('path');
const R = require('../www/review.js');
let fail = 0, n = 0;
function ok(c, m) { n++; if (c) console.log('✓ ' + m); else { fail++; console.log('✗ ' + m); } }
const mem = () => { const m = {}; return { m, get: (k) => (k in m ? m[k] : null), set: (k, v) => { m[k] = String(v); } }; };
function rig(o) {
  o = o || {};
  const st = o.storage || mem(), clock = { d: new Date(2026, 11, 3, 10, 0) }, calls = { n: 0 }, timers = [];
  const plugin = { requestReview: () => { calls.n++; return Promise.resolve({ requested: true }); } };
  const blocked = { why: '' };
  const r = R.create({ storage: st, native: () => (o.noNative ? null : plugin), now: () => clock.d, isBlocked: () => blocked.why,
    setTimeout: (f, ms) => { timers.push({ f, ms }); }, delayMs: 1200, retryMs: 1500, retryMax: 3 });
  const setDay = (k) => { clock.d = new Date(2026, 11, 3 + k - 1, 9 + (k % 5), 30); };
  const flush = async () => { while (timers.length) { const t = timers.shift(); t.f(); await Promise.resolve(); await Promise.resolve(); await Promise.resolve(); } };
  return { st, r, clock, calls, blocked, setDay, timers, flush };
}
(async () => {
  ok(JSON.stringify(R.REVIEW_DAYS) === '[2,4,6]', 'REVIEW_DAYS is exactly [2,4,6]: ' + JSON.stringify(R.REVIEW_DAYS));
  ok(R.FIRST_KEY === 'voiceLedger.review.first_ymd' && R.ASKED_KEY === 'voiceLedger.review.asked_days_v1', 'keys: ' + R.FIRST_KEY + ' / ' + R.ASKED_KEY);
  // day math
  ok(R.dayNumber('2026-12-03', '2026-12-03') === 1, 'same calendar day = day 1');
  ok(R.dayNumber('2026-12-03', '2026-12-04') === 2, 'next calendar day = day 2 (even 1 minute after midnight)');
  ok(R.dayNumber('2026-12-31', '2027-01-02') === 3, 'year boundary day 3');
  ok(R.dayNumber('2026-02-27', '2026-03-01') === 3, 'month boundary day 3');
  ok(R.dayNumber('', '2026-12-04') === 0 && R.dayNumber('x', 'y') === 0, 'bad input = 0');

  // days 1..8 : try twice each day
  {
    const t = rig(); t.r.recordFirstLaunch();
    ok(t.st.m[R.FIRST_KEY] === '2026-12-03', 'first launch recorded = today 2026-12-03');
    const askedByDay = {};
    for (let day = 1; day <= 8; day++) {
      t.setDay(day);
      const before = t.calls.n;
      const a = await t.r.maybeAsk('add'), b = await t.r.maybeAsk('add');
      askedByDay[day] = t.calls.n - before;
      if ([2, 4, 6].includes(day)) ok(a.asked === true && b.asked === false && b.reason === 'already', `day ${day}: asks once, 2nd try same day = ${b.reason}`);
      else ok(a.asked === false && b.asked === false, `day ${day}: never asks (${a.reason})`);
    }
    ok(JSON.stringify(askedByDay) === JSON.stringify({ 1: 0, 2: 1, 3: 0, 4: 1, 5: 0, 6: 1, 7: 0, 8: 0 }), 'calls per day ' + JSON.stringify(askedByDay));
    ok(t.st.m[R.ASKED_KEY] === '2,4,6', 'asked_days_v1 = ' + t.st.m[R.ASKED_KEY]);
  }
  // day 1 add never asks even via afterAdd
  { const t = rig(); t.r.recordFirstLaunch(); t.r.afterAdd(); await t.flush(); ok(t.calls.n === 0, 'day 1 afterAdd: 0 asks'); }
  // day 2 afterAdd: delayed, then asks; second add same day no ask
  {
    const t = rig(); t.r.recordFirstLaunch(); t.setDay(2);
    t.r.afterAdd(); ok(t.calls.n === 0 && t.timers[0].ms === 1200, 'afterAdd waits 1200ms before asking (no immediate call)');
    await t.flush(); ok(t.calls.n === 1, 'day 2 afterAdd after settle: asks once');
    t.r.afterAdd(); await t.flush(); ok(t.calls.n === 1, 'twice on day 2: still 1 call');
    ok(t.st.m[R.ASKED_KEY] === '2', 'recorded at call time: ' + t.st.m[R.ASKED_KEY]);
  }
  // blocked states: paywall, recording, camera/scan, settings: not asked, retried same day, not recorded
  for (const why of ['paywall-mask', 'recording', 'scan-mask', 'pw-settings-mask', 'edit-mask', 'budget-toast']) {
    const t = rig(); t.r.recordFirstLaunch(); t.setDay(2); t.blocked.why = why;
    t.r.afterAdd(); await t.flush();
    ok(t.calls.n === 0 && !t.st.m[R.ASKED_KEY], `blocked by ${why}: 0 asks, day not recorded (retries exhausted)`);
  }
  // blocked then unblocked same day: retry asks
  { const t = rig(); t.r.recordFirstLaunch(); t.setDay(4); t.blocked.why = 'paywall-mask';
    t.r.afterAdd(); await Promise.resolve(); const f = t.timers.shift(); f.f(); await Promise.resolve(); await Promise.resolve(); await Promise.resolve();
    ok(t.calls.n === 0 && t.timers.length === 1 && t.timers[0].ms === 1500, 'blocked: retry scheduled in 1500ms');
    t.blocked.why = ''; await t.flush(); ok(t.calls.n === 1, 'unblocked later same day 4: asks'); }
  // retry does not carry to next day
  { const t = rig(); t.r.recordFirstLaunch(); t.setDay(2); t.blocked.why = 'recording'; t.r.afterAdd();
    const f = t.timers.shift(); f.f(); await Promise.resolve(); await Promise.resolve(); await Promise.resolve();
    t.setDay(3); t.blocked.why = ''; await t.flush(); ok(t.calls.n === 0, 'retry after midnight is dropped (not carried to day 3)');
    t.setDay(4); const r = await t.r.maybeAsk('x'); ok(r.asked === true, 'day 4 still asks normally, day 2 miss did not consume it'); }
  // missed day 2 entirely: day 3 no, day 4 yes
  { const t = rig(); t.r.recordFirstLaunch(); t.setDay(3); const a = await t.r.maybeAsk('x'); t.setDay(4); const b = await t.r.maybeAsk('x');
    ok(!a.asked && b.asked, 'skipped day 2 → day 3 no, day 4 yes'); }
  // cold launch: recordFirstLaunch alone never calls the plugin, even on day 2
  { const st = mem(); st.set(R.FIRST_KEY, '2026-12-03'); const t = rig({ storage: st }); t.setDay(2); t.r.recordFirstLaunch(); await t.flush();
    ok(t.calls.n === 0, 'cold launch on day 2 (recordFirstLaunch only): 0 asks'); }
  // not native
  { const t = rig({ noNative: true }); t.r.recordFirstLaunch(); t.setDay(2); const a = await t.r.maybeAsk('x'); t.r.afterAdd(); await t.flush();
    ok(!a.asked && a.reason === 'no-plugin' && t.calls.n === 0 && !t.st.m[R.ASKED_KEY], 'no Capacitor/web: never calls, nothing recorded'); }
  // plugin that throws: not recorded
  { const st = mem(); const r = R.create({ storage: st, native: () => ({ requestReview() { throw new Error('x'); } }), now: () => new Date(2026, 11, 4), isBlocked: () => '' }); st.set(R.FIRST_KEY, '2026-12-03');
    const a = await r.maybeAsk('x'); ok(!a.asked && !st.m[R.ASKED_KEY], 'throwing plugin: not recorded'); }
  // first launch not overwritten
  { const st = mem(); st.set(R.FIRST_KEY, '2026-11-01'); const t = rig({ storage: st }); ok(t.r.recordFirstLaunch() === '2026-11-01', 'existing first_ymd kept (no reset)'); }
  // legacy keys never read
  { const st = mem(); const reads = []; const spy = { get: (k) => { reads.push(k); return st.get(k); }, set: st.set };
    const r = R.create({ storage: spy, native: () => ({ requestReview: async () => ({}) }), now: () => new Date(2026, 11, 4), isBlocked: () => '' }); r.recordFirstLaunch(); await r.maybeAsk('x');
    ok(reads.every((k) => k.startsWith('voiceLedger.review.')), 'only voiceLedger.review.* keys read: ' + [...new Set(reads)].join(',')); }

  // ---- static wiring checks on app.js ----
  const app = fs.readFileSync(path.join(__dirname, '../www/app.js'), 'utf8');
  const ae = app.slice(app.indexOf('function addExpense('), app.indexOf('function submitText('));
  const seed = app.slice(app.indexOf('function seedIfNeeded('), app.indexOf('function seedIfNeeded(') + 900);
  ok(/review\.afterAdd\(\)/.test(ae) && ae.indexOf('review.afterAdd') > ae.indexOf('expenses.push(e)') && ae.indexOf('review.afterAdd') > ae.indexOf('if (!gate()) return null'), 'addExpense: afterAdd runs after gate + push + render');
  ok((app.match(/review\.afterAdd\(\)/g) || []).length === 1, 'exactly one afterAdd call site');
  ok(!/review\./.test(seed), 'seedIfNeeded does not touch review (seed data never triggers)');
  const blk = app.slice(app.indexOf('function reviewBlockedReason'), app.indexOf('var review ='));
  ['paywall-mask', 'pw-settings-mask', 'edit-mask', 'fill-mask', 'budget-mask', 'scan-mask', 'photo-viewer', 'budget-toast', 'holding', 'srActive', 'document.hidden'].forEach((k) => ok(blk.includes(k), 'blocked-check covers ' + k));
  ok(/native: function \(\) \{ return ledgerNative\(\); \}/.test(app), 'native only via ledgerNative() (needs Capacitor.isNativePlatform)');
  ok(!/xj_|xiaojinlou|wabao|voiceLedger\.seeded[^']*review/.test(fs.readFileSync(path.join(__dirname, '../www/review.js'), 'utf8').replace(/宵禁楼/g, '')), 'review.js reads no 宵禁楼/寻宝记 keys');
  const html = fs.readFileSync(path.join(__dirname, '../www/index.html'), 'utf8');
  ok(html.indexOf('<script src="review.js">') > 0 && html.indexOf('<script src="review.js">') < html.indexOf('<script src="app.js">'), 'index.html loads review.js before app.js');
  const sw = fs.readFileSync(path.join(__dirname, '../plugins/capacitor-ledger-native/ios/Sources/LedgerNativePlugin/LedgerNativePlugin.swift'), 'utf8');
  ok(/CAPPluginMethod\(name: "requestReview"/.test(sw) && /@objc func requestReview\(/.test(sw), 'Swift: method + CAPPluginMethod registered');
  console.log(`\n${n - fail}/${n} passed`); process.exit(fail ? 1 : 0);
})();
