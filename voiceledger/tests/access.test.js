'use strict';
// 订阅状态：none / trial / active / cancelled / grace / retry / expired / revoked、离线、回拨、重装、调试开关
const A = require('../www/access.js');
const H = A.HOUR, D = A.DAY;
let fail = 0, n = 0;
function ok(c, m) { n++; if (c) console.log('✓ ' + m); else { fail++; console.log('✗ ' + m); } }
const mem = () => { const m = {}; return { get: (k) => (k in m ? m[k] : null), set: (k, v) => { m[k] = String(v); }, remove: (k) => { delete m[k]; } }; };
const kc = (o) => ({ get: async (k) => (k in o ? o[k] : null), set: async (k, v) => { o[k] = v; } });
const T0 = Date.parse('2026-12-03T10:00:00+09:00');
let info = { state: 'none', entitled: false };
function mk(clock, local, K, store) { return A.create({ now: () => clock.t, local, keychain: K ? kc(K) : null, store: store === undefined ? { entitlement: async () => info } : store }); }
async function boot(clock, local, K, store) { const a = mk(clock, local, K, store); a.initSync(); await a.sync(); return a; }

(async () => {
  let clock = { t: T0 }, local = mem(), K = {};
  // none：从没订阅 → 上锁（可以看旧账）
  info = { state: 'none', entitled: false };
  let a = await boot(clock, local, K);
  ok(a.status().state === 'none' && a.status().locked && !a.canAdd(), 'none：从没订阅 → 新增上锁');
  // trial：开始 3 天免费试用
  info = { state: 'subscribed', entitled: true, isTrial: true, willRenew: true, expiresAt: T0 + 3 * D };
  await a.sync(); let s = a.status();
  ok(s.state === 'trial' && !s.locked && s.days === 3 && s.isTrial, 'trial：免费试用中，剩 3 天，解锁');
  clock.t = T0 + 3 * D - 60000; ok(a.status().state === 'trial' && a.status().minutes === 1, 'trial：到期前 1 分钟仍可用');
  // 试用结束前取消 → cancelled：还能用到期
  info = { state: 'subscribed', entitled: true, isTrial: true, willRenew: false, expiresAt: T0 + 3 * D };
  clock.t = T0 + 1 * D; await a.sync();
  ok(a.status().state === 'cancelled' && !a.status().locked, 'cancelled：试用中取消续订 → 仍可用到试用结束');
  clock.t = T0 + 3 * D + 1000; ok(a.status().state === 'expired' && a.status().locked, '取消后试用结束 → expired，上锁（没有扣款）');
  // 试用转正 → active
  clock = { t: T0 + 3 * D + 5000 };
  info = { state: 'subscribed', entitled: true, isTrial: false, willRenew: true, expiresAt: T0 + 33 * D };
  await a.sync(); s = a.status();
  ok(s.state === 'active' && !s.locked && s.days === 29, 'active：试用转正式订阅（月付）→ 解锁');
  // 续订：到期时间往后滚
  clock.t = T0 + 33 * D - 1000; info = { state: 'subscribed', entitled: true, isTrial: false, willRenew: true, expiresAt: T0 + 63 * D }; await a.sync();
  ok(a.status().state === 'active', 'renewed：续订后继续解锁');
  // 离线：StoreKit 报错，缓存到期时间内继续可用，过期后上锁
  const off = await boot(clock, local, K, { entitlement: async () => { throw new Error('offline'); } });
  ok(off.status().state === 'active', '离线启动：用本地缓存的到期时间，仍解锁');
  clock.t = T0 + 70 * D; ok(off.status().state === 'expired' && off.status().locked, '离线 + 已过缓存到期时间 → 上锁');
  // 扣款宽限期 grace：到期时间已过但 StoreKit 说在宽限期 → 仍可用
  clock = { t: T0 + 64 * D }; local = mem(); K = {};
  info = { state: 'grace', entitled: true, isTrial: false, willRenew: true, expiresAt: T0 + 63 * D, graceUntil: T0 + 70 * D };
  a = await boot(clock, local, K); s = a.status();
  ok(s.state === 'grace' && !s.locked, 'grace：扣款失败的宽限期内 → 仍可用');
  clock.t = T0 + 71 * D; ok(a.status().state === 'expired' && a.status().locked, '宽限期结束 → 上锁');
  // 扣款重试（无宽限）：StoreKit 说 retry → 上锁，提示更新付款方式
  clock = { t: T0 + 64 * D }; local = mem(); K = {};
  info = { state: 'retry', entitled: false, isTrial: false, willRenew: true, expiresAt: T0 + 63 * D };
  a = await boot(clock, local, K);
  ok(a.status().state === 'retry' && a.status().locked, 'retry：扣款重试中（无宽限）→ 上锁（付费墙提示更新付款方式）');
  // 退款 / 撤销
  clock = { t: T0 + 1 * D }; local = mem(); K = {};
  info = { state: 'subscribed', entitled: true, isTrial: false, willRenew: true, expiresAt: T0 + 30 * D };
  a = await boot(clock, local, K); ok(a.status().state === 'active', '（退款前）active');
  info = { state: 'revoked', entitled: false, expiresAt: T0 + 30 * D }; await a.apply(info);
  ok(a.status().state === 'expired' && a.status().locked, 'revoked：退款 / 撤销 → 立刻上锁（即使没到期）');
  // 防回拨：到期后把时钟拨回去，重启仍然上锁；StoreKit 也说 none（离线）
  clock = { t: T0 }; local = mem(); K = {};
  info = { state: 'subscribed', entitled: true, isTrial: true, willRenew: true, expiresAt: T0 + 3 * D };
  a = await boot(clock, local, K);
  clock.t = T0 + 4 * D; ok(a.status().state === 'expired', '试用结束后上锁');
  clock.t = T0 + 1 * D;
  ok(a.status().state === 'expired' && a.status().locked, '把系统时间拨回试用期内（进程内）→ 仍然上锁');
  info = { state: 'none', entitled: false };
  const b = await boot(clock, local, K); ok(b.status().locked, '拨回时钟 + 重启 App → 仍然上锁（maxSeen）');
  // 卸载重装：localStorage 清空，钥匙串在；StoreKit 暂时空（离线）→ 缓存仍有效
  clock = { t: T0 + 2 * D }; local = mem(); K = {};
  info = { state: 'subscribed', entitled: true, isTrial: false, willRenew: true, expiresAt: T0 + 20 * D };
  a = await boot(clock, local, K);
  info = { state: 'none', entitled: false };
  const r = await boot(clock, mem(), K); ok(r.status().state === 'active', '重装（localStorage 空、钥匙串有缓存、StoreKit 暂空）→ 仍解锁');
  const r2 = await boot(clock, mem(), {}); ok(r2.status().state === 'none' && r2.status().locked, '重装且无任何记录 → none，等 StoreKit / 恢复购买');
  info = { state: 'subscribed', entitled: true, isTrial: false, willRenew: true, expiresAt: T0 + 20 * D };
  const r3 = await boot(clock, mem(), {}); ok(r3.status().state === 'active', '重装后 StoreKit 恢复了订阅 → 自动解锁');
  // 调试开关：默认关；只能锁，不能解锁
  clock = { t: T0 }; local = mem(); K = {};
  info = { state: 'subscribed', entitled: true, isTrial: false, willRenew: true, expiresAt: T0 + 20 * D };
  a = await boot(clock, local, K);
  ok(!a.status().debug && !a.status().locked, '调试开关默认关');
  a.setDebugExpire(true); ok(a.status().locked && a.status().debug, '开启：强制上锁（用来测付费墙）');
  a.setDebugExpire(false); ok(!a.status().locked && a.status().state === 'active', '关闭：恢复真实状态');
  info = { state: 'none', entitled: false }; a = await boot({ t: T0 }, mem(), {}); a.setDebugExpire(true); a.setDebugExpire(false);
  ok(a.status().locked, '调试开关不能把没订阅的人解锁');
  // 钥匙串报错 → 只用本地
  const bad = { get: async () => { throw new Error('x'); }, set: async () => { throw new Error('x'); } };
  info = { state: 'subscribed', entitled: true, isTrial: false, willRenew: true, expiresAt: T0 + 20 * D };
  a = A.create({ now: () => T0, local: mem(), keychain: bad, store: { entitlement: async () => info } }); a.initSync(); await a.sync();
  ok(a.status().state === 'active', '钥匙串读写报错 → 仍按 StoreKit / 本地缓存工作');
  console.log(fail ? '\n' + fail + ' 项失败' : '\n全部 ' + n + ' 项订阅状态检查通过');
  process.exit(fail ? 1 : 0);
})();
