/* メモ（备忘）：买菜清单 / 哪天有什么事 + 定时提醒
 *  - 数据只存本机 localStorage 独立键 voiceLedger.memos.v1，不碰记账数据
 *  - 自然语言解析（中/日/英）：日期词、时间词、「下班/退勤」= 设置里的下班时间（默认 17:00）
 *  - 带时间的备忘排两次本地通知（提前 60 分钟 + 到点）；没说时间的备忘在当天
 *    下班时间提醒一次（不提前）。Capacitor LocalNotifications；
 *    网页环境没有插件时静默跳过。编辑/删除/完成时取消对应通知。
 */
(function (global) {
  'use strict';
  var LS_MEMOS = 'voiceLedger.memos.v1';
  var LS_OFFWORK = 'voiceLedger.offwork.v1';   // "17:00"
  var DEFAULT_OFFWORK = '17:00';

  // ---------- 日期工具（本地时区） ----------
  function pad(n) { return (n < 10 ? '0' : '') + n; }
  function fmt(d) { return d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()); }
  function parseISO(iso) { var p = String(iso).split('-'); return new Date(+p[0], +p[1] - 1, +p[2]); }
  function addDaysISO(iso, n) { var d = parseISO(iso); d.setDate(d.getDate() + n); return fmt(d); }

  // ---------- 自然语言解析 ----------
  var CN_NUM = { '一': 1, '二': 2, '三': 3, '四': 4, '五': 5, '六': 6, '七': 7, '八': 8, '九': 9, '十': 10, '十一': 11, '十二': 12 };
  function num(s) {
    if (s == null) return null;
    s = String(s).trim();
    if (/^\d+$/.test(s)) return parseInt(s, 10);
    if (CN_NUM[s] != null) return CN_NUM[s];
    var m = /^十([一二三四五六七八九])$/.exec(s); if (m) return 10 + CN_NUM[m[1]];
    m = /^([一二三四五六七八九])十$/.exec(s); if (m) return CN_NUM[m[1]] * 10;
    m = /^([一二三四五六七八九])十([一二三四五六七八九])$/.exec(s); if (m) return CN_NUM[m[1]] * 10 + CN_NUM[m[2]];
    return null;
  }
  var NUMPAT = '(\\d{1,2}|[一二三四五六七八九十]{1,3})';

  // parseMemo(text, {now: Date, offWork: 'HH:MM'}) → {text, date, time, items}
  function parseMemo(raw, opts) {
    opts = opts || {};
    var now = opts.now || new Date();
    var offWork = /^\d{1,2}:\d{2}$/.test(opts.offWork || '') ? opts.offWork : DEFAULT_OFFWORK;
    var today = fmt(now);
    var s = String(raw || '').replace(/[０-９]/g, function (c) { return String.fromCharCode(c.charCodeAt(0) - 0xFEE0); }).trim();
    var date = null, time = null;
    function cut(re) { var m = re.exec(s); if (m) s = (s.slice(0, m.index) + ' ' + s.slice(m.index + m[0].length)).trim(); return m; }

    // --- 日期 ---
    var m;
    if (cut(/明後日|あさって|后天|day after tomorrow/i)) date = addDaysISO(today, 2);
    else if (cut(/明日|あした|あす|明天|tomorrow/i)) date = addDaysISO(today, 1);
    else if (cut(/今日|きょう|今天|today/i)) date = today;
    if (!date && (m = cut(/(来月|今月)?月末/))) {
      // 月末 = 当月最后一天（来月末 = 下月最后一天）
      var eom = new Date(now.getFullYear(), now.getMonth() + (m[1] === '来月' ? 2 : 1), 0);
      date = fmt(eom);
    }
    if (!date && (m = cut(new RegExp(NUMPAT + '月' + NUMPAT + '[日号]')))) {
      var mo = num(m[1]), dy = num(m[2]);
      if (mo >= 1 && mo <= 12 && dy >= 1 && dy <= 31) {
        var cand = new Date(now.getFullYear(), mo - 1, dy);
        if (fmt(cand) < today) cand = new Date(now.getFullYear() + 1, mo - 1, dy);
        date = fmt(cand);
      }
    }
    if (!date && (m = cut(/(再来週|来週|今週|下|这|本)?の?(?:(?:周|星期|礼拜)([一二三四五六日天])|([月火水木金土日])曜(?:日)?)/))) {
      var wdMap = { '日': 0, '天': 0, '一': 1, '二': 2, '三': 3, '四': 4, '五': 5, '六': 6, '月': 1, '火': 2, '水': 3, '木': 4, '金': 5, '土': 6 };
      var want = wdMap[m[2] || m[3]];
      var weekPrefix = m[1] || '';
      if (weekPrefix) {
        // 以周一为一周之始，算「本周的那个星期几」再按前缀偏移
        var mondayOffset = (now.getDay() + 6) % 7;          // 今天距本周一几天
        var wantOffset = (want + 6) % 7;                    // 目标星期几距周一几天
        var thisWeek = addDaysISO(today, wantOffset - mondayOffset);
        if (weekPrefix === '来週' || weekPrefix === '下') date = addDaysISO(thisWeek, 7);
        else if (weekPrefix === '再来週') date = addDaysISO(thisWeek, 14);
        else date = thisWeek < today ? addDaysISO(thisWeek, 7) : thisWeek;   // 今週/这周：已过则下周
      } else {
        var diff = (want - now.getDay() + 7) % 7;
        date = addDaysISO(today, diff);
      }
    }
    if (!date && (m = cut(new RegExp('(?:^|[^\\d月])' + NUMPAT + '[号日](?![\\d])')))) {
      var dnum = num(m[1]);
      if (dnum >= 1 && dnum <= 31) {
        var c2 = new Date(now.getFullYear(), now.getMonth(), dnum);
        if (fmt(c2) < today) c2 = new Date(now.getFullYear(), now.getMonth() + 1, dnum);
        date = fmt(c2);
      }
    }

    // --- 时间 ---
    // 相对时间（15分後 / 1時間後 / 15分钟后）：要在钟点正则前，否则「1時間後」会被当成 1時
    if ((m = cut(new RegExp(NUMPAT + '\\s*(分後|分钟后|分鐘後|時間後|小时后|小時後)')))) {
      var amt = num(m[1]);
      if (amt != null) {
        var isHour = /時間後|小时后|小時後/.test(m[2]);
        var target = new Date(now.getTime() + amt * (isHour ? 3600000 : 60000));
        time = pad(target.getHours()) + ':' + pad(target.getMinutes());
        if (!date) date = fmt(target);   // 跨天则日期 +1；已说具体日期则只取时间
      }
    } else if (cut(/半時間後|半小时后/)) {
      var target2 = new Date(now.getTime() + 30 * 60000);
      time = pad(target2.getHours()) + ':' + pad(target2.getMinutes());
      if (!date) date = fmt(target2);
    }
    if (!time && cut(/下班|退勤したら|退勤後|退勤|仕事終わったら|仕事終わり|帰ったら|帰りに|after work/i)) time = offWork;
    // 前缀分类：午前/朝/早上 = 上午（按字面）；午後/夕方/晩/夜/晚上 = 下午（+12）
    var PM_PREFIX = { '午後': 1, '下午': 1, '夕方': 1, '晩': 1, '今晩': 1, '晚上': 1, '今晚': 1, '夜': 1 };
    var AM_PREFIX = { '午前': 1, '上午': 1, '早上': 1, '早晨': 1, '朝': 1, '夜中': 1, '凌晨': 1 };
    if (!time && (m = cut(/(午前|上午|早上|早晨|朝|夜中|凌晨|午後|下午|夕方|今晩|晩|晚上|今晚|夜)?\s*(\d{1,2})[:：](\d{2})/))) {
      var h = +m[2], mi = +m[3];
      if (PM_PREFIX[m[1]] && h < 12) h += 12;
      if (h <= 23 && mi <= 59) time = pad(h) + ':' + pad(mi);
    }
    if (!time && (m = cut(new RegExp('(午前|上午|早上|早晨|朝|夜中|凌晨|午後|下午|夕方|今晩|晩|晚上|今晚|夜)?\\s*' + NUMPAT + '[点時时](半|' + NUMPAT + '分)?')))) {
      var h2 = num(m[2]), mi2 = m[3] === '半' ? 30 : (m[4] != null ? num(m[4]) : 0);
      if (h2 != null) {
        if (PM_PREFIX[m[1]] && h2 < 12) h2 += 12;
        // 裸「X時/X点」默认下午：白天说「3時」几乎都是 15:00；1〜7 時 +12，
        // 8〜11 時保持上午，12 時 = 12:00。有午前/朝等上午前缀时按字面。
        else if (!AM_PREFIX[m[1]] && h2 >= 1 && h2 <= 7) h2 += 12;
      }
      if (h2 != null && h2 <= 23 && mi2 != null && mi2 <= 59) time = pad(h2) + ':' + pad(mi2);
    }
    if (!time) {
      if (cut(/朝イチ|朝一|早上|上午|朝(?=[にの、でから\s]|$)|morning/i)) time = '08:00';
      else if (cut(/昼休み|中午|昼(?=[にの、でから\s]|$)|noon/i)) time = '12:00';
      else if (cut(/夕方(?=[にの、でから\s]|$)/)) time = '17:00';
      // 晚上/夜/晩 只说时段没说几点：不默认时间（用户 2026-12-15 定），
      // 视为无具体时间备忘，按下班提醒（下班前 60 分钟 + 下班时间）。
      // 只切掉时段词保持正文干净；「晚上7点/夜7時」在上面钟点解析里已处理。
      else cut(/晚上|今晚|今晩|晩(?=[にの、でから\s]|$)|夜(?=[にの、でから\s]|$)|evening|tonight/i);
    }

    // --- 清单拆分：买/買う/buy 后面的东西 ---
    var items = null;
    var FOODS = ['鸡蛋', '牛奶', '面包', '米饭', '大米', '酱油', '豆腐', '白菜', '土豆', '西红柿', '黄瓜', '葱', '姜', '蒜', '猪肉', '牛肉', '鸡肉', '鱼', '虾', '苹果', '香蕉', '橘子', '纸巾', '洗衣液', '洗发水', '牙膏', '啤酒', '可乐', '咖啡', '茶叶', '盐', '糖', '油', '面条', '饺子', '卵', '牛乳', 'パン', '米', '醤油', '野菜', '肉', '魚', '果物', 'ビール', 'コーヒー'];
    function cleanItem(x) {
      // 剥掉拆分段首尾残留的助词/连接残片（したら・に・へ・の・を 等）。
      // 助词只在后面跟汉字/片假名时剥，避免误伤 にんじん・のり・はくさい 这类词本身。
      var y = x, prev;
      do {   // 反复剥：「の に卵」这类多层残留一次剥不干净
        prev = y;
        y = y.replace(/^したら/, '')
             .replace(/^[、，,・\s]+/, '')
             .replace(/^[にへのはがを](?=[一-龥ァ-ヶA-Za-z0-9\s]|$)/, '');
      } while (y !== prev);
      return y.replace(/(を|、|，|,|・|\s)+$/, '').trim();
    }
    function splitTail(tail) {
      var parts = tail.split(/[、，,・\/]|和|と|\s+|\band\b/i).map(cleanItem).filter(Boolean);
      if (parts.length >= 2) return parts;
      // 无分隔符（如「鸡蛋牛奶」）：用常见食材词典贪心切分，全覆盖才拆，拆不准不拆
      var rest = tail, out = [];
      while (rest) {
        var hit = null;
        for (var i = 0; i < FOODS.length; i++) {
          if (rest.indexOf(FOODS[i]) === 0 && (!hit || FOODS[i].length > hit.length)) hit = FOODS[i];
        }
        if (!hit) return null;
        out.push(hit); rest = rest.slice(hit.length);
      }
      return out.length >= 2 ? out : null;
    }
    var buyM = /(买|buy)\s*(.+)$/i.exec(s);
    // 日语买法（含关西弁）：〜を買う / 買うてきて / 買ってきて / 買わな（あかん）、を 可省略
    var jpBuyM = !buyM && /(.+?)(?:を)?(買うてきて|買ってきて|買うて|買って|買わなあかん|買わな|買います|買いたい|買う)/.exec(s);
    // 「買い物：卵 牛乳 パン」式开头
    var listHeadM = !buyM && !jpBuyM && /(?:買い物|买菜|购物)[:：]\s*(.+)$/.exec(s);
    var tailRaw = buyM ? buyM[2] : (jpBuyM ? jpBuyM[1] : (listHeadM ? listHeadM[1] : null));
    if (tailRaw) {
      var tail = cleanItem(tailRaw.replace(/[。．.！!？?]+$/, '').trim());
      var parts2 = splitTail(tail);
      if (parts2 && parts2.every(function (x) { return x.length <= 12; })) {
        items = parts2.map(function (x) { return { text: x, done: false }; });
      }
    }
    if (!items && !buyM && !jpBuyM) {
      // 纯列举（卵と牛乳とネギ）：と/、/・分隔的 2 个以上短名词段、以名词结尾就拆。
      // 段里带助词（に/へ/を/は/が）或动词尾巴的不是清单（如「銀行と郵便局に行く」），不拆。
      var bare = cleanItem(s.replace(/[。．.！!？?]+$/, '').trim());
      if (/[と、・]/.test(bare)) {
        var segs = bare.split(/[と、，,・\/]/).map(cleanItem).filter(Boolean);
        var nounLike = segs.length >= 2 && segs.every(function (x) {
          return x.length <= 12 && !/[にへをがは]/.test(x) && !/(行く|する|ます|です|たい|ない|れる|られる)$/.test(x);
        });
        if (nounLike) items = segs.map(function (x) { return { text: x, done: false }; });
      }
    }
    // 多行输入自动成清单
    if (!items && /\n/.test(String(raw || ''))) {
      var lines = String(raw).split(/\n+/).map(function (x) { return x.trim(); }).filter(Boolean);
      if (lines.length >= 2) items = lines.map(function (x) { return { text: x, done: false }; });
    }

    // 正文清理：切掉日期/时间后剥残留的 の|に|へ|後|中|したら 前缀和多余空格
    var text = s.replace(/\s+/g, ' ').trim();
    // 助词残留只在后面跟汉字/片假名/空格时剥，避免误伤 のり・にんじん・中秋 这类词本身
    text = text.replace(/^したら/, '')
               .replace(/^(?:[、，,・\s]+|[のにへ](?=[一-龥ァ-ヶA-Za-z0-9\s])|後(?!で)|中(?=[に\s]))+/, '')
               .replace(/[、，,・\s]+$/, '').trim();
    if (!text) text = String(raw || '').trim();
    return { text: text, date: date || today, time: time, items: items };
  }

  // 通知排程计划（纯函数，可测）：返回 [{slot:0|1, at:Date, early:bool}]
  // 带时间：提前 60 分钟(slot 0) + 到点(slot 1)；无时间：当天「下班时间」一次(slot 1，不提前)。
  // 已过去的时刻不排（不补发）；已完成的备忘不排。
  function planNotifs(memo, offWork, nowMs) {
    if (!memo || memo.done) return [];
    var ow = /^\d{1,2}:\d{2}$/.test(offWork || '') ? offWork : DEFAULT_OFFWORK;
    var t = memo.time || ow;
    var d = parseISO(memo.date), p = t.split(':');
    d.setHours(+p[0], +p[1], 0, 0);
    // 带时间：提前 60 分钟 + 到点；无时间：下班前 60 分钟 + 下班时间。已过的时刻不排。
    var out = [];
    var early = new Date(d.getTime() - 60 * 60000);
    if (early.getTime() > nowMs) out.push({ slot: 0, at: early, early: true });
    if (d.getTime() > nowMs) out.push({ slot: 1, at: d, early: false });
    return out;
  }

  var api = { parseMemo: parseMemo, planNotifs: planNotifs, LS_MEMOS: LS_MEMOS, LS_OFFWORK: LS_OFFWORK, DEFAULT_OFFWORK: DEFAULT_OFFWORK };
  if (typeof module !== 'undefined' && module.exports) { module.exports = api; return; }
  global.LedgerMemo = api;

  // ================= 以下为浏览器 UI（node 下不执行） =================
  var I = global.I18N;
  function T(k, v) { return I.t(k, v); }
  function $(id) { return document.getElementById(id); }
  function esc(t) { return String(t == null ? '' : t).replace(/[&<>"]/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]; }); }
  function todayISO() { return fmt(new Date()); }
  function uid() { return 'm' + Date.now().toString(36) + Math.random().toString(36).slice(2, 8); }

  var memos = [];
  function loadMemos() {
    try { memos = JSON.parse(localStorage.getItem(LS_MEMOS) || '[]'); } catch (e) { memos = []; }
    if (!Array.isArray(memos)) memos = [];
  }
  function saveMemos() { try { localStorage.setItem(LS_MEMOS, JSON.stringify(memos)); } catch (e) {} }
  function offWorkTime() {
    var v = null;
    try { v = localStorage.getItem(LS_OFFWORK); } catch (e) {}
    return /^\d{1,2}:\d{2}$/.test(v || '') ? v : DEFAULT_OFFWORK;
  }

  // ---------- 本地通知（提前 60 分钟 + 到点） ----------
  function LN() {
    return (global.Capacitor && global.Capacitor.Plugins && global.Capacitor.Plugins.LocalNotifications) || null;
  }
  function isNative() {
    return !!(global.Capacitor && global.Capacitor.isNativePlatform && global.Capacitor.isNativePlatform());
  }
  function showToast(text) {
    if (global.LedgerToast) { global.LedgerToast(text); return; }
    var box = $('toast'), txt = $('toast-text');   // app.js 未就绪时的兜底
    if (!box || !txt) return;
    txt.textContent = text;
    var u = $('toast-undo'), p = $('toast-photo');
    if (u) u.hidden = true;
    if (p) p.hidden = true;
    box.hidden = false;
    clearTimeout(showToast._t);
    showToast._t = setTimeout(function () { box.hidden = true; }, 6000);
  }
  // 由 memo id 派生两个稳定的通知 id（不同种子哈希，空间 20 亿，多条备忘不易撞）。
  // 旧版 id 空间只有 1 亿，取消时新旧两套一起取消，避免升级后旧通知残留重复响。
  function hashId(s, seed) {
    var h = seed;
    for (var i = 0; i < s.length; i++) h = ((h * 31) + s.charCodeAt(i)) >>> 0;
    return (h % 2000000000) + 1;
  }
  function notifIds(memo) {
    var s = String(memo.id);
    var a = hashId(s, 7), b = hashId(s, 131);
    if (b === a) b += 1;
    return [a, b];
  }
  function legacyNotifIds(memo) {
    var h = 0, s = String(memo.id);
    for (var i = 0; i < s.length; i++) h = ((h * 31) + s.charCodeAt(i)) >>> 0;
    var base = (h % 100000000) * 10;
    return [base + 1, base + 2];
  }
  function cancelNotifs(memo) {
    var ln = LN(); if (!ln) return;
    var ids = notifIds(memo).concat(legacyNotifIds(memo));
    try { ln.cancel({ notifications: ids.map(function (id) { return { id: id }; }) }).catch(function () {}); } catch (e) {}
  }
  // 权限闸门：granted 才排；prompt 先请求；denied 明确 toast 引导去系统设置，不再静默失败。
  // 注意插件 schedule() 的 promise 在原生 center.add 完成前就 resolve，权限被拒时
  // add 的错误到不了 JS，所以必须在这里自己查权限，不能只靠 schedule 的 catch。
  function withNotifPermission(ln, announce, go) {
    function denied() { if (announce) showToast(T('memo_notif_denied')); }
    function failed() { if (announce) showToast(T('memo_notif_fail')); }
    try {
      ln.checkPermissions().then(function (st) {
        if (st && st.display === 'granted') { go(); return; }
        if (st && st.display === 'denied') { denied(); return; }
        ln.requestPermissions().then(function (r) {
          if (r && r.display === 'granted') go(); else denied();
        }).catch(failed);
      }).catch(function () {
        // 查权限本身失败时直接试排，schedule 的 catch 再兜底报错
        go();
      });
    } catch (e) { failed(); }
  }
  function scheduleNotifs(memo, announce) {
    if (memo.done) return;
    var ln = LN();
    if (!ln) {   // 网页环境没插件是正常的，静默；原生 App 里没插件说明构建有问题，要可见
      if (announce && isNative()) showToast(T('memo_notif_unavailable'));
      return;
    }
    var ids = notifIds(memo);
    var list = planNotifs(memo, offWorkTime(), Date.now()).map(function (n) {
      // 搞怪语音通知声：带时间的备忘用 remind_*，无时间（下班提醒）用 offwork_*。
      // sound 给 bundle 内路径（cap sync 后 www 在 public/ 下）；文件找不到或格式
      // 不被 iOS 通知声支持时系统自动用默认声，通知本身不会被丢弃。
      // 语音开关关时也要有默认声——不写 sound 字段的话通知是完全静音的。
      var scene = memo.time ? (n.early ? 'remind_early' : 'remind_now')
                            : (n.early ? 'offwork_early' : 'offwork_now');
      var sound = global.VoicePack ? global.VoicePack.notifSound(scene) : null;
      return { id: ids[n.slot], title: T('app_title'),
               body: n.early ? T('memo_notif_early', { text: memo.text, time: memo.time || offWorkTime() }) : memo.text,
               schedule: { at: n.at },
               // 时效性通知：突破专注模式/勿扰，亮屏+响声+震动（需 time-sensitive entitlement）
               interruptionLevel: 'timeSensitive',
               sound: sound || 'notif_chime5.caf',
               extra: { memoId: memo.id, scene: scene, early: !!n.early } };
    });
    if (!list.length) {
      // 今天的时间已经过了还设提醒：明确告诉用户不会响，别让人干等
      if (announce && memo.time && memo.date === todayISO()) showToast(T('memo_notif_past'));
      return;
    }
    withNotifPermission(ln, announce, function () {
      try {
        ln.schedule({ notifications: list }).catch(function () {
          if (announce) showToast(T('memo_notif_fail'));
        });
      } catch (e) { if (announce) showToast(T('memo_notif_fail')); }
    });
  }
  // 前台到点：iOS 横幅可能被专注模式压掉，App 内再播一句互动语音 + toast 兜底。
  // 点通知进 App 时切到备忘页。
  var notifListenersBound = false;
  function bindNotifListeners() {
    var ln = LN();
    if (!ln || !ln.addListener || notifListenersBound) return;
    notifListenersBound = true;
    ln.addListener('localNotificationReceived', function (n) {
      var scene = (n && n.extra && n.extra.scene) || 'remind_now';
      if (n && n.body) showToast(n.body);
      vibrateWithChime();
      // 通知声现在是「约 5 秒铃铛 + 猫语音」，App 内补播的这句等铃铛响完再播，免得盖住铃铛
      if (global.VoicePack) setTimeout(function () { global.VoicePack.play(scene); }, 5200);
    });
    ln.addListener('localNotificationActionPerformed', function (ev) {
      if (ev && ev.actionId && ev.actionId !== 'tap') return;
      var btn = document.querySelector('.tabbar button[data-tab="memo"]');
      if (btn) btn.click();
    });
  }
  // 前台到点：跟着约 5 秒铃铛一起震（原生小插件 LedgerNative.vibrateFor，每约 0.7 秒震一下）。
  // 只有 App 在前台时能做到；后台/锁屏时 iOS 不让 App 控制震动，只震系统自己那一下。
  function vibrateWithChime() {
    try {
      var C = global.Capacitor;
      var p = C && C.Plugins && C.Plugins.LedgerNative;
      if (p && typeof p.vibrateFor === 'function' && (!C.isNativePlatform || C.isNativePlatform())) {
        p.vibrateFor({ durationMs: 5000 }).catch(function () {});
      }
    } catch (e) {}
  }
  // 设置页「测试提醒」：1 分钟后一条，方便真机验证权限/专注模式/声音
  var TEST_NOTIF_ID = 2000000005;   // 备忘 id 上限 20 亿，不会撞
  function scheduleTestNotif() {
    var ln = LN();
    if (!ln) { showToast(T(isNative() ? 'memo_notif_unavailable' : 'memo_notif_fail')); return; }
    withNotifPermission(ln, true, function () {
      var scene = 'remind_now';
      var sound = global.VoicePack ? global.VoicePack.notifSound(scene) : null;
      try {
        ln.schedule({ notifications: [{
          id: TEST_NOTIF_ID, title: T('app_title'), body: T('notif_test_body'),
          schedule: { at: new Date(Date.now() + 60000) },
          interruptionLevel: 'timeSensitive',
          sound: sound || 'notif_chime5.caf',
          extra: { scene: scene, early: false, test: true }
        }] }).then(function () { showToast(T('notif_test_scheduled')); })
          .catch(function () { showToast(T('memo_notif_fail')); });
      } catch (e) { showToast(T('memo_notif_fail')); }
    });
  }

  // ---------- 渲染 ----------
  function dateLabel(iso) {
    var d = parseISO(iso);
    var wd = I.list('weekday_short')[d.getDay()];
    return T('date_fmt', { m: d.getMonth() + 1, d: d.getDate(), wd: wd, mon: I.list('months_short')[d.getMonth()] });
  }
  function memoCard(memo, overdue) {
    var itemsHTML = '';
    if (memo.items && memo.items.length) {
      itemsHTML = '<ul class="memo-items">' + memo.items.map(function (it, i) {
        return '<li><button type="button" class="memo-check' + (it.done ? ' on' : '') + '" data-memo-item="' + esc(memo.id) + ':' + i + '" aria-label="' + esc(T('memo_check_aria')) + '">' + (it.done ? '✓' : '') + '</button>' +
          '<span class="memo-item-text' + (it.done ? ' done' : '') + '">' + esc(it.text) + '</span></li>';
      }).join('') + '</ul>';
    }
    var when = dateLabel(memo.date) + (memo.time ? ' ' + memo.time : '');
    var remindHint = '';
    if (!memo.time && !memo.done) {   // 无时间备忘：下班时间提醒一次，卡片上标出来（已过时刻不标）
      var ow = offWorkTime(), rd = parseISO(memo.date), rp = ow.split(':');
      rd.setHours(+rp[0], +rp[1], 0, 0);
      if (rd.getTime() > Date.now()) remindHint = '⏰ ' + T('memo_remind_at', { time: ow });
    }
    return '<div class="memo-card' + (memo.done ? ' is-done' : '') + (overdue ? ' is-overdue' : '') + '">' +
      '<button type="button" class="memo-check memo-main-check' + (memo.done ? ' on' : '') + '" data-memo-done="' + esc(memo.id) + '" aria-label="' + esc(T('memo_check_aria')) + '">' + (memo.done ? '✓' : '') + '</button>' +
      '<div class="memo-main">' +
        '<div class="memo-text">' + esc(memo.text) + '</div>' +
        '<div class="memo-when">' + (memo.time ? '⏰ ' : '') + esc(when) + (remindHint ? ' · ' + esc(remindHint) : '') + '</div>' +
        itemsHTML +
      '</div>' +
      '<button type="button" class="memo-edit-btn" data-memo-edit="' + esc(memo.id) + '" aria-label="' + esc(T('memo_edit_aria')) + '">✎</button>' +
    '</div>';
  }
  function render() {
    var box = $('memo-list'); if (!box) return;
    var today = todayISO(), tomorrow = addDaysISO(today, 1);
    var sorted = memos.slice().sort(function (a, b) {
      if (a.date !== b.date) return a.date < b.date ? -1 : 1;
      var ow = offWorkTime(), ta = a.time || ow, tb = b.time || ow;
      if (ta !== tb) return ta < tb ? -1 : 1;
      return (a.createdAt || 0) - (b.createdAt || 0);
    });
    var groups = [
      { key: 'memo_group_overdue', list: sorted.filter(function (m) { return !m.done && m.date < today; }), overdue: true },
      { key: 'memo_group_today', list: sorted.filter(function (m) { return m.date === today && (m.done || m.date >= today); }) },
      { key: 'memo_group_tomorrow', list: sorted.filter(function (m) { return m.date === tomorrow; }) },
      { key: 'memo_group_future', list: sorted.filter(function (m) { return m.date > tomorrow; }) },
      { key: 'memo_group_past', list: sorted.filter(function (m) { return m.done && m.date < today; }) }
    ];
    var html = '';
    groups.forEach(function (g) {
      if (!g.list.length) return;
      html += '<div class="list-title memo-group-title' + (g.overdue ? ' is-overdue' : '') + '">' + esc(T(g.key)) + '</div>';
      html += g.list.map(function (m) { return memoCard(m, !!g.overdue); }).join('');
    });
    if (!html) html = '<div class="memo-empty"><div class="memo-empty-title">' + esc(T('memo_empty')) + '</div><div class="memo-empty-hint">' + esc(T('memo_empty_hint')) + '</div></div>';
    box.innerHTML = html;
  }
  api.render = render;

  // ---------- 增删改 ----------
  function addMemoFromText(raw, timeOverride) {
    var p = parseMemo(raw, { now: new Date(), offWork: offWorkTime() });
    if (timeOverride) p.time = timeOverride;   // 确认框里手动改的时间优先于解析结果
    var memo = { id: uid(), text: p.text, date: p.date, time: p.time, items: p.items, done: false, createdAt: Date.now() };
    memos.push(memo); saveMemos(); render(); scheduleNotifs(memo, true);
    if (global.VoicePack) global.VoicePack.play('memo_add');
    return memo;
  }
  api.addFromText = addMemoFromText;   // 记账弹窗「记成备忘」入口
  function findMemo(id) { for (var i = 0; i < memos.length; i++) if (memos[i].id === id) return memos[i]; return null; }

  var editingId = null;
  function openEdit(memo) {
    editingId = memo.id;
    $('me-text').value = memo.text;
    $('me-date').value = memo.date;
    $('me-time').value = memo.time || '';
    $('me-items').value = memo.items ? memo.items.map(function (it) { return it.text; }).join('\n') : '';
    $('memo-edit-mask').hidden = false;
  }
  function closeEdit() { $('memo-edit-mask').hidden = true; editingId = null; }

  // ---------- 语音（备忘页长按说话，识别文字填进输入框） ----------
  var memoHolding = false, memoSession = '', memoBanked = '', memoWebRec = null, memoRetryMode = false;
  function SR() { return (global.Capacitor && global.Capacitor.Plugins && global.Capacitor.Plugins.SpeechRecognition) || null; }
  function memoLive() {
    var t = (memoBanked + (memoBanked && memoSession ? ' ' : '') + memoSession).trim();
    var el = $('memo-live'); if (el) el.textContent = t ? '「' + t + '」' : '';
    return t;
  }
  function memoVoiceStart(ev) {
    ev.preventDefault();
    if (memoHolding) return;
    var sr = SR(), WebSR = global.SpeechRecognition || global.webkitSpeechRecognition || null;
    if (!sr && !WebSR) { var el = $('memo-live'); if (el) el.textContent = T('mic_unavailable'); return; }
    memoHolding = true; memoBanked = ''; memoSession = '';
    if (global.VoicePack) global.VoicePack.setRecording(true);
    var mb1 = $('memo-mic-btn'); if (mb1) mb1.classList.add('recording');
    $('memo-mic-hint').textContent = T('memo_listening');
    if (sr) {
      var go = function () {
        if (!memoHolding) return;
        sr.start({ language: I.speechLocale, partialResults: true, maxResults: 2, popup: false }).catch(function () {});
      };
      sr.checkPermissions().then(function (st) {
        if (st && st.speechRecognition === 'granted') go();
        else sr.requestPermissions().then(function (r) {
          if (r && r.speechRecognition === 'granted') go();
          else { memoHolding = false; memoRetryMode = false; var mb3 = $('memo-mic-btn'); if (mb3) mb3.classList.remove('recording'); $('memo-live').textContent = T('mic_denied'); }
        }).catch(go);
      }).catch(go);
    } else {
      try {
        memoWebRec = new WebSR();
        memoWebRec.lang = I.speechLocale; memoWebRec.interimResults = true; memoWebRec.continuous = true;
        memoWebRec.onresult = function (e) {
          var txt = '';
          for (var i = 0; i < e.results.length; i++) txt += e.results[i][0].transcript;
          memoSession = txt; memoLive();
        };
        memoWebRec.onend = function () {
          if (memoHolding) {
            if (memoSession) { memoBanked = (memoBanked + ' ' + memoSession).trim(); memoSession = ''; memoLive(); }
            try { memoWebRec.start(); } catch (e) {}
          }
        };
        memoWebRec.start();
      } catch (e) {}
    }
  }
  function memoVoiceEnd(ev) {
    if (ev) ev.preventDefault();
    if (!memoHolding) return;
    memoHolding = false;
    var mb2 = $('memo-mic-btn'); if (mb2) mb2.classList.remove('recording');
    $('memo-mic-hint').textContent = T('mic_hold');
    var finish = function () {
      if (global.VoicePack) global.VoicePack.setRecording(false);
      var t = (memoBanked + ' ' + memoSession).trim();
      memoBanked = ''; memoSession = ''; $('memo-live').textContent = '';
      if (memoRetryMode) {           // 重说：只更新确认层里的文字，不保存
        memoRetryMode = false;
        if (t) { $('mv-text').value = t; mvTimeOverride = null; updateVoicePreview(); }
      } else if (t) openVoiceConfirm(t);   // 先弹可编辑确认层，确认后才解析保存
      else $('memo-live').textContent = T('mic_nothing');
    };
    var sr = SR();
    if (sr) sr.stop().catch(function () {}).then(function () { setTimeout(finish, 150); });
    else if (memoWebRec) { try { memoWebRec.stop(); } catch (e) {} setTimeout(finish, 150); }
    else finish();
  }
  // 原生识别的中间结果（app.js 的监听写的是记账页，这里单独接一份给备忘页）
  (function bindNativePartial() {
    var sr = SR(); if (!sr || !sr.addListener) return;
    sr.addListener('partialResults', function (data) {
      if (!memoHolding) return;
      if (data && data.matches && data.matches.length) { memoSession = data.matches[0]; memoLive(); }
    });
    sr.addListener('listeningState', function (st) {
      var listening = st && (st.status === 'started' || st.listening === true);
      if (!listening && memoHolding) {
        if (memoSession) { memoBanked = (memoBanked + ' ' + memoSession).trim(); memoSession = ''; memoLive(); }
        setTimeout(function () {
          if (memoHolding) sr.start({ language: I.speechLocale, partialResults: true, maxResults: 2, popup: false }).catch(function () {});
        }, 300);   // 等音频会话释放再续听，防重复 start 闪退
      }
    });
  })();

  // 确认框解析预览：识别文本下方实时显示解析出的日期/时间/清单，点时间可直接改
  var mvTimeOverride = null;
  function updateVoicePreview() {
    var dateEl = $('mv-preview-date'), timeBtn = $('mv-preview-time'), restEl = $('mv-preview-rest');
    if (!dateEl || !timeBtn || !restEl) return;
    var p = parseMemo($('mv-text').value, { now: new Date(), offWork: offWorkTime() });
    var shownTime = mvTimeOverride || p.time || offWorkTime();
    dateEl.textContent = dateLabel(p.date);
    timeBtn.textContent = '⏰ ' + shownTime;
    var rest = [];
    if (!mvTimeOverride && !p.time) rest.push(T('memo_preview_offwork'));
    if (p.items && p.items.length) rest.push(T('memo_preview_items', { items: p.items.map(function (it) { return it.text; }).join(I.lang === 'en' ? ', ' : '、') }));
    restEl.textContent = rest.length ? '· ' + rest.join(' · ') : '';
  }
  function openVoiceConfirm(text) {
    $('mv-text').value = text;
    mvTimeOverride = null;
    var ti = $('mv-time-input'); if (ti) ti.hidden = true;
    $('memo-voice-mask').hidden = false;
    updateVoicePreview();
  }
  function closeVoiceConfirm() { $('memo-voice-mask').hidden = true; }

  function doAdd() {
    var v = $('memo-input').value.trim();
    if (!v) return;
    $('memo-input').value = '';
    addMemoFromText(v);
  }

  function init() {
    loadMemos();
    bindNotifListeners();
    var testBtn = $('notif-test-btn');
    if (testBtn) testBtn.addEventListener('click', scheduleTestNotif);
    var addBtn = $('memo-add-btn'); if (!addBtn) return;
    addBtn.addEventListener('click', doAdd);
    $('memo-input').addEventListener('keydown', function (e) { if (e.key === 'Enter') doAdd(); });
    $('memo-voice-form').addEventListener('submit', function (ev) {
      ev.preventDefault();
      var v = $('mv-text').value.trim();
      var override = mvTimeOverride;
      closeVoiceConfirm();
      if (v) addMemoFromText(v, override);
    });
    // 解析预览：手动改文字实时更新；点时间弹出 time input 直接改
    $('mv-text').addEventListener('input', function () { mvTimeOverride = null; updateVoicePreview(); });
    $('mv-preview-time').addEventListener('click', function () {
      var ti = $('mv-time-input');
      var p = parseMemo($('mv-text').value, { now: new Date(), offWork: offWorkTime() });
      ti.value = mvTimeOverride || p.time || offWorkTime();
      ti.hidden = !ti.hidden;
      if (!ti.hidden && ti.showPicker) { try { ti.showPicker(); } catch (e) {} }
    });
    $('mv-time-input').addEventListener('change', function () {
      if (/^\d{1,2}:\d{2}$/.test(this.value)) mvTimeOverride = this.value;
      this.hidden = true;
      updateVoicePreview();
    });
    $('mv-cancel').addEventListener('click', closeVoiceConfirm);
    var retryBtn = $('mv-retry');
    retryBtn.addEventListener('pointerdown', function (ev) {
      memoRetryMode = true;
      memoVoiceStart(ev);
      retryBtn.textContent = T('memo_listening');
    });
    var retryEnd = function (ev) {
      if (!memoHolding || !memoRetryMode) return;
      memoVoiceEnd(ev);
      retryBtn.textContent = T('memo_voice_retry');
    };
    retryBtn.addEventListener('pointerup', retryEnd);
    retryBtn.addEventListener('pointercancel', retryEnd);
    retryBtn.addEventListener('pointerleave', retryEnd);
    retryBtn.addEventListener('contextmenu', function (e) { e.preventDefault(); });

    var mic = $('memo-mic-btn');
    mic.addEventListener('pointerdown', memoVoiceStart);
    mic.addEventListener('pointerup', memoVoiceEnd);
    mic.addEventListener('pointercancel', memoVoiceEnd);
    mic.addEventListener('pointerleave', function (e) { if (memoHolding) memoVoiceEnd(e); });
    mic.addEventListener('contextmenu', function (e) { e.preventDefault(); });

    $('memo-list').addEventListener('click', function (ev) {
      var doneBtn = ev.target.closest('[data-memo-done]');
      var itemBtn = ev.target.closest('[data-memo-item]');
      var editBtn = ev.target.closest('[data-memo-edit]');
      if (doneBtn) {
        var m1 = findMemo(doneBtn.getAttribute('data-memo-done')); if (!m1) return;
        m1.done = !m1.done;
        if (m1.done) cancelNotifs(m1); else scheduleNotifs(m1, true);
        saveMemos(); render();
        if (m1.done && global.VoicePack) global.VoicePack.play('memo_done');
        return;
      }
      if (itemBtn) {
        var parts = itemBtn.getAttribute('data-memo-item').split(':');
        var m2 = findMemo(parts[0]); if (!m2 || !m2.items) return;
        var it = m2.items[+parts[1]]; if (!it) return;
        it.done = !it.done;
        var allDone = m2.items.every(function (x) { return x.done; });
        if (allDone) { m2.done = true; cancelNotifs(m2); }
        saveMemos(); render();
        if (it.done && global.VoicePack) global.VoicePack.play(allDone ? 'memo_done' : 'item_check');
        return;
      }
      if (editBtn) {
        var m3 = findMemo(editBtn.getAttribute('data-memo-edit')); if (m3) openEdit(m3);
      }
    });

    $('me-cancel').addEventListener('click', closeEdit);
    $('me-delete').addEventListener('click', function () {
      var m = findMemo(editingId); if (!m) { closeEdit(); return; }
      cancelNotifs(m);
      memos = memos.filter(function (x) { return x.id !== m.id; });
      saveMemos(); closeEdit(); render();
      if (global.VoicePack) global.VoicePack.play('delete');
    });
    $('memo-edit-form').addEventListener('submit', function (ev) {
      ev.preventDefault();
      var m = findMemo(editingId); if (!m) { closeEdit(); return; }
      cancelNotifs(m);
      m.text = $('me-text').value.trim() || m.text;
      m.date = $('me-date').value || m.date;
      m.time = $('me-time').value || null;
      var lines = $('me-items').value.split(/\n+/).map(function (x) { return x.trim(); }).filter(Boolean);
      m.items = lines.length ? lines.map(function (x, i) {
        var old = m.items && m.items[i];
        return { text: x, done: !!(old && old.text === x && old.done) };
      }) : null;
      saveMemos(); closeEdit(); render();
      if (!m.done) scheduleNotifs(m, true);
    });

    // 设置页「下班时间」
    var ow = $('offwork-input');
    if (ow) {
      ow.value = offWorkTime();
      ow.addEventListener('change', function () {
        if (!/^\d{1,2}:\d{2}$/.test(ow.value)) return;
        try { localStorage.setItem(LS_OFFWORK, ow.value); } catch (e) {}
        // 下班时间改了：已排的无时间备忘按新时间重排（带时间的备忘不受影响）
        memos.forEach(function (m) { if (!m.done && !m.time) { cancelNotifs(m); scheduleNotifs(m); } });
        render();
      });
    }
    render();
  }
  api.init = init;
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init);
  else init();
})(typeof window !== 'undefined' ? window : this);
