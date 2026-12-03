// 邀请好友 / 推荐免费月：设置面板里的区块。规则全部由服务器裁决（invite_server），这里只负责显示和调用。
// 没有配置服务器地址（LedgerInviteConfig.base 为空）时，付费用户看到「准备中」，不会有任何本地解锁或购买。
(function (global) {
  'use strict';
  var HOUR = 3600e3;
  function cfg() { return global.LedgerInviteConfig || {}; }
  function fmtDate(ms) {   // YYYY-MM-DD（东京时间）
    return new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Tokyo', year: 'numeric', month: '2-digit', day: '2-digit' }).format(new Date(+ms));
  }
  function remaining(ms, now) {
    var left = Math.max(0, ms - now);
    return { h: Math.floor(left / HOUR), m: Math.floor((left % HOUR) / 60000), done: left <= 0 };
  }
  var ERR = { invalid_code: 'inv_err_invalid', own_code: 'inv_err_own', code_full: 'inv_err_full', window_closed: 'inv_err_window', already_used: 'inv_err_used', locked_not_paid: 'inv_err_locked' };

  function createClient(getSigned) {
    function call(path, extra) {
      var c = cfg(); if (!c.base) return Promise.reject(new Error('no_server'));
      var f = c.fetch || global.fetch.bind(global);
      return Promise.resolve(getSigned()).then(function (signed) {
        if (!signed) throw new Error('no_signed');
        var body = { signedTransaction: signed }; for (var k in (extra || {})) body[k] = extra[k];
        return f(c.base.replace(/\/$/, '') + path, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(body) });
      }).then(function (r) { return r.json(); });
    }
    return { status: function () { return call('/invite/status'); }, enter: function (code) { return call('/invite/enter', { code: code }); }, claim: function () { return call('/invite/claim'); } };
  }

  // 纯渲染：根据 {paid, srv, now, lang} 生成区块 DOM（srv = 服务器 status，可为 null/'unavailable'）
  function render(box, o, T) {
    var h = '';
    function esc(s) { return String(s).replace(/[&<>"]/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]; }); }
    var head = '<div class="inv-head"><span class="inv-ico" aria-hidden="true">🎁</span><span class="inv-title">' + esc(T('inv_title')) + '</span></div>';
    box.classList.toggle('inv-gray', !o.paid);
    box.setAttribute('aria-disabled', o.paid ? 'false' : 'true');
    if (!o.paid) { box.innerHTML = head + '<div class="inv-note">' + esc(T('inv_locked')) + '</div>'; return; }
    var s = o.srv;
    if (!s || s === 'unavailable') { box.innerHTML = head + '<div class="inv-note">' + esc(T(s === 'unavailable' ? 'inv_offline' : 'inv_soon')) + '</div>'; return; }
    if (s === 'loading') { box.innerHTML = head + '<div class="inv-note">' + esc(T('inv_loading')) + '</div>'; return; }
    h += head;
    h += '<div class="inv-label-row"><span class="inv-label">' + esc(T('inv_my_code')) + '</span>' +
         (s.freeUntil ? '<span class="inv-free" id="inv-free">' + esc(T('inv_free_until', { date: fmtDate(s.freeUntil) })) + '</span>' : '') + '</div>';
    h += '<div class="inv-code-row"><span class="inv-code" id="inv-code">' + esc(s.code || '') + '</span>' +
         '<button type="button" class="inv-btn" id="inv-copy">' + esc(T('inv_copy')) + '</button><button type="button" class="inv-btn" id="inv-share">' + esc(T('inv_share')) + '</button></div>';
    h += '<div class="inv-line" id="inv-count">' + esc(T('inv_count', { n: s.inviteRewardsUsed, max: s.inviteRewardsMax })) + '</div>';
    if (s.canEnterCode && s.enterCodeWindowEndsAt) {
      var r = remaining(s.enterCodeWindowEndsAt, o.now);
      h += '<div class="inv-label">' + esc(T('inv_enter_label')) + '</div>' +
           '<div class="inv-enter-row"><input id="inv-input" class="inv-input" maxlength="12" autocapitalize="characters" autocomplete="off" spellcheck="false" placeholder="' + esc(T('inv_enter_ph')) + '">' +
           '<button type="button" class="inv-btn inv-go" id="inv-enter">' + esc(T('inv_enter_btn')) + '</button></div>' +
           '<div class="inv-line" id="inv-window">' + esc(T('inv_window_left', { h: r.h, m: r.m })) + '</div>';
    } else if (s.alreadyReferred) h += '<div class="inv-line" id="inv-entered">' + esc(T('inv_entered_done')) + '</div>';
    else if (!s.freeUntil) h += '<div class="inv-line" id="inv-closed">' + esc(T('inv_window_closed')) + '</div>';
    if (s.freeMonthsQueued > 0) {
      var on = !!cfg().purchaseEnabled;
      h += '<button type="button" class="inv-btn inv-claim" id="inv-claim"' + (on ? '' : ' disabled') + '>' + esc(T(on ? 'inv_claim' : 'inv_claim_soon', { n: s.freeMonthsQueued })) + '</button>';
    }
    h += '<div class="inv-msg" id="inv-msg" role="status" aria-live="polite"></div>';
    box.innerHTML = h;
  }
  global.LedgerInvite = { render: render, createClient: createClient, fmtDate: fmtDate, remaining: remaining, ERR: ERR };
  if (typeof module !== 'undefined' && module.exports) module.exports = global.LedgerInvite;
})(typeof window !== 'undefined' ? window : globalThis);
