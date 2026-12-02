/* 语音记账 · 自带版主逻辑（数据存本机 localStorage，不依赖任何服务器） */
(function () {
  'use strict';
  var P = window.LedgerParser;
  var CATEGORIES = P.CATEGORIES;
  var LS_KEY = 'voiceLedger.expenses.v1';
  var LS_SEED = 'voiceLedger.seeded.v1';

  // ---------- 日期工具（本地时区） ----------
  function pad(n) { return (n < 10 ? '0' : '') + n; }
  function fmt(d) { return d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()); }
  function todayISO() { return fmt(new Date()); }
  function parseISO(iso) { var p = iso.split('-'); return new Date(+p[0], +p[1] - 1, +p[2]); }
  function addDays(iso, n) { var d = parseISO(iso); d.setDate(d.getDate() + n); return fmt(d); }
  var WEEKDAYS = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];
  function dateLabel(iso) {
    var d = parseISO(iso);
    return (d.getMonth() + 1) + '月' + d.getDate() + '日 ' + WEEKDAYS[d.getDay()];
  }
  function timeLabel(ms) {
    return new Intl.DateTimeFormat('zh-CN', { timeZone: 'Asia/Tokyo', hour: '2-digit', minute: '2-digit', hour12: false }).format(new Date(ms));
  }
  function fullTimeLabel(ms) {
    return new Intl.DateTimeFormat('zh-CN', { timeZone: 'Asia/Tokyo', month: 'numeric', day: 'numeric', hour: '2-digit', minute: '2-digit', hour12: false }).format(new Date(ms));
  }
  function money(n) { return '¥' + Math.round(n).toLocaleString('ja-JP'); }
  function uid() { return 'e' + Date.now().toString(36) + Math.random().toString(36).slice(2, 8); }

  // ---------- 数据 ----------
  var expenses = [];
  function save() { try { localStorage.setItem(LS_KEY, JSON.stringify(expenses)); } catch (e) {} }
  function load() {
    try { expenses = JSON.parse(localStorage.getItem(LS_KEY) || '[]'); } catch (e) { expenses = []; }
    if (!Array.isArray(expenses)) expenses = [];
  }
  function seedIfNeeded() {
    if (localStorage.getItem(LS_SEED)) return;
    // 用户线上版已有的 4 笔账（录入时间为东京时间）
    var seed = [
      { amount: 500, category: '电费', date: '2026-12-02', payment: 'mobile', note: '电费', raw: '电费500', createdAt: Date.parse('2026-12-02T20:38:00+09:00') },
      { amount: 500, category: '吃饭', date: '2026-12-02', payment: 'cash', note: '吃饭', raw: '吃饭500', createdAt: Date.parse('2026-12-02T20:43:00+09:00') },
      { amount: 500, category: '电费', date: '2026-11-30', payment: 'mobile', note: '电费', raw: '11月电费500', createdAt: Date.parse('2026-12-02T20:51:00+09:00') },
      { amount: 680, category: '吃饭', date: '2026-12-02', payment: 'mobile', note: '吃饭', raw: '吃饭680', createdAt: Date.parse('2026-12-02T21:00:00+09:00') }
    ];
    seed.forEach(function (s, i) { s.id = 'seed' + (i + 1); expenses.push(s); });
    try { localStorage.setItem(LS_SEED, '1'); } catch (e) {}
    save();
  }

  // ---------- 状态 ----------
  var viewDate = todayISO();
  var weekAnchor = todayISO();
  var monthAnchor = todayISO().slice(0, 7); // YYYY-MM
  var yearAnchor = +todayISO().slice(0, 4);
  var editingId = null;
  var fillParsed = null;

  function $(id) { return document.getElementById(id); }
  function sum(list) { return list.reduce(function (s, e) { return s + (+e.amount || 0); }, 0); }
  function byDate(iso) { return expenses.filter(function (e) { return e.date === iso; }); }
  function inRange(from, to) { return expenses.filter(function (e) { return e.date >= from && e.date <= to; }); }

  // ---------- Toast ----------
  var toastTimer = null, lastAddedId = null;
  function toast(text, undoId) {
    $('toast-text').textContent = text;
    lastAddedId = undoId || null;
    $('toast-undo').hidden = !undoId;
    $('toast').hidden = false;
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () { $('toast').hidden = true; }, 4500);
  }
  $('toast-undo').addEventListener('click', function () {
    if (lastAddedId) {
      expenses = expenses.filter(function (e) { return e.id !== lastAddedId; });
      save(); renderAll();
    }
    $('toast').hidden = true;
  });

  // ---------- 记账 ----------
  function describe(e) {
    var when = e.date === todayISO() ? '今天' : dateLabel(e.date);
    return '已记一笔：' + (e.note || e.category) + ' ' + money(e.amount) + '（' + when + '）';
  }
  function addExpense(fields) {
    var e = {
      id: uid(),
      amount: fields.amount, category: fields.category, note: fields.note || '',
      payment: fields.payment, date: fields.date, raw: fields.raw || '',
      createdAt: Date.now()
    };
    expenses.push(e); save();
    viewDate = e.date;
    renderAll();
    toast(describe(e), e.id);
    return e;
  }
  function submitText(text) {
    var r = P.parseExpense(text, todayISO());
    if (r.amount === null || !(r.amount > 0)) { openFill(r); return; }
    addExpense(r);
  }

  // ---------- 每日视图 ----------
  function renderDay() {
    var isToday = viewDate === todayISO();
    $('day-title').textContent = dateLabel(viewDate) + (isToday ? ' · 今天' : '');
    $('back-today-row').hidden = isToday;
    $('day-picker').value = viewDate;
    var list = byDate(viewDate).slice().sort(function (a, b) { return a.createdAt - b.createdAt; });
    var total = sum(list);
    var mob = sum(list.filter(function (e) { return e.payment !== 'cash'; }));
    var cash = total - mob;
    $('day-count').textContent = '共 ' + list.length + ' 笔 · 总花费';
    $('day-total').textContent = money(total);
    $('day-mobile').textContent = money(mob);
    $('day-cash').textContent = money(cash);
    $('day-bar').style.width = total > 0 ? (mob / total * 100) + '%' : '0%';
    var box = $('day-list');
    box.innerHTML = '';
    if (!list.length) { box.innerHTML = '<div class="empty-tip">这一天还没有账</div>'; return; }
    list.forEach(function (e) {
      var div = document.createElement('div');
      div.className = 'entry';
      var sub = e.category + ' · ' + (e.payment === 'cash' ? '现金付款' : '手机付款');
      var entryDay = new Intl.DateTimeFormat('zh-CN', { timeZone: 'Asia/Tokyo', year: 'numeric', month: 'numeric', day: 'numeric' }).format(new Date(e.createdAt));
      var viewDay = new Intl.DateTimeFormat('zh-CN', { timeZone: 'Asia/Tokyo', year: 'numeric', month: 'numeric', day: 'numeric' }).format(parseISO(e.date));
      if (entryDay !== viewDay) sub += ' · ' + fullTimeLabel(e.createdAt) + ' 录入';
      div.innerHTML = '<div class="entry-time"></div><div class="entry-main"><div class="entry-note"></div><div class="entry-sub"></div></div><div class="entry-amount"></div>';
      div.querySelector('.entry-time').textContent = timeLabel(e.createdAt);
      div.querySelector('.entry-note').textContent = e.note || e.category;
      div.querySelector('.entry-sub').textContent = sub;
      div.querySelector('.entry-amount').textContent = money(e.amount);
      div.addEventListener('click', function () { openEdit(e.id); });
      box.appendChild(div);
    });
  }
  $('day-prev').addEventListener('click', function () { viewDate = addDays(viewDate, -1); renderDay(); });
  $('day-next').addEventListener('click', function () { viewDate = addDays(viewDate, 1); renderDay(); });
  $('day-title').addEventListener('click', function () {
    var row = $('day-picker-row');
    row.hidden = !row.hidden;
    if (!row.hidden) { $('day-picker').value = viewDate; try { $('day-picker').showPicker(); } catch (e) {} }
  });
  $('day-picker').addEventListener('change', function () {
    if (this.value) { viewDate = this.value; $('day-picker-row').hidden = true; renderDay(); }
  });
  $('back-today').addEventListener('click', function () { viewDate = todayISO(); renderDay(); });

  // ---------- 统计公共 ----------
  function paySplitHTML(list) {
    var total = sum(list);
    var mob = sum(list.filter(function (e) { return e.payment !== 'cash'; }));
    var pct = total > 0 ? Math.round(mob / total * 100) : 0;
    return '<div class="pay-split"><div class="pay-split-head"><span>📱 手机付款 <b>' + money(mob) + '</b></span>' +
      '<span><b>' + money(total - mob) + '</b> 现金付款 💴</span></div>' +
      '<div class="pay-bar"><div class="pay-bar-mobile" style="width:' + pct + '%"></div></div></div>';
  }
  function categoryHTML(list) {
    var map = {};
    list.forEach(function (e) { map[e.category] = (map[e.category] || 0) + (+e.amount || 0); });
    var rows = Object.keys(map).sort(function (a, b) { return map[b] - map[a]; })
      .map(function (c) { return '<div class="cat-row"><span>' + c + '</span><span class="amt">' + money(map[c]) + '</span></div>'; }).join('');
    return '<div class="stat-card"><div class="section-title">按类别</div>' + (rows || '<div class="empty-tip">暂无</div>') + '</div>';
  }
  function mondayOf(iso) { var d = parseISO(iso); var off = (d.getDay() + 6) % 7; d.setDate(d.getDate() - off); return fmt(d); }

  function renderWeek() {
    var mon = mondayOf(weekAnchor), sun = addDays(mon, 6);
    $('week-title').textContent = dateLabel(mon) + ' – ' + dateLabel(sun);
    var list = inRange(mon, sun);
    var total = sum(list);
    var days = [], max = 0, i, iso, s;
    for (i = 0; i < 7; i++) { iso = addDays(mon, i); s = sum(byDate(iso)); days.push({ iso: iso, sum: s }); if (s > max) max = s; }
    var bars = days.map(function (d) {
      var h = max > 0 ? Math.max(3, Math.round(d.sum / max * 78)) : 3;
      var lbl = ['一', '二', '三', '四', '五', '六', '日'][(parseISO(d.iso).getDay() + 6) % 7];
      return '<div class="bar-col"><div class="bar-value">' + (d.sum ? Math.round(d.sum) : '') + '</div><div class="bar" style="height:' + h + 'px"></div><div class="bar-label">周' + lbl + '</div></div>';
    }).join('');
    var dayRows = days.filter(function (d) { return d.sum > 0; }).map(function (d) {
      return '<div class="month-row"><span>' + dateLabel(d.iso) + '</span><span class="amt">' + money(d.sum) + '</span></div>';
    }).join('');
    $('week-body').innerHTML =
      '<div class="stat-card"><div class="stat-sub">本周总花费</div><div class="stat-total">' + money(total) + '</div>' +
      '<div class="bars">' + bars + '</div></div>' +
      '<div style="margin-top:14px">' + paySplitHTML(list) + '</div>' +
      (dayRows ? '<div class="stat-card"><div class="section-title">按天</div>' + dayRows + '</div>' : '') +
      categoryHTML(list);
  }
  $('week-prev').addEventListener('click', function () { weekAnchor = addDays(weekAnchor, -7); renderWeek(); });
  $('week-next').addEventListener('click', function () { weekAnchor = addDays(weekAnchor, 7); renderWeek(); });

  function renderMonth() {
    var y = +monthAnchor.slice(0, 4), m = +monthAnchor.slice(5, 7);
    $('month-title').textContent = y + '年' + m + '月';
    var from = fmt(new Date(y, m - 1, 1)), to = fmt(new Date(y, m, 0));
    var list = inRange(from, to);
    var total = sum(list);
    var daysInMonth = new Date(y, m, 0).getDate();
    var elapsed = (monthAnchor === todayISO().slice(0, 7)) ? +todayISO().slice(8, 10) : daysInMonth;
    var avg = elapsed > 0 ? Math.round(total / elapsed) : 0;
    $('month-body').innerHTML =
      '<div class="stat-card"><div class="stat-sub">本月总花费</div><div class="stat-total">' + money(total) + '</div>' +
      '<div class="stat-sub">日均 ' + money(avg) + ' · 共 ' + list.length + ' 笔</div></div>' +
      '<div style="margin-top:14px">' + paySplitHTML(list) + '</div>' +
      categoryHTML(list);
  }
  function shiftMonth(delta) {
    var y = +monthAnchor.slice(0, 4), m = +monthAnchor.slice(5, 7) + delta;
    while (m < 1) { m += 12; y -= 1; } while (m > 12) { m -= 12; y += 1; }
    monthAnchor = y + '-' + pad(m);
  }
  $('month-prev').addEventListener('click', function () { shiftMonth(-1); renderMonth(); });
  $('month-next').addEventListener('click', function () { shiftMonth(1); renderMonth(); });

  function renderYear() {
    $('year-title').textContent = yearAnchor + '年';
    var list = inRange(yearAnchor + '-01-01', yearAnchor + '-12-31');
    var total = sum(list);
    var rows = '', monthsWithData = 0, i, mm, ml, ms;
    for (i = 1; i <= 12; i++) {
      mm = yearAnchor + '-' + pad(i);
      ml = list.filter(function (e) { return e.date.slice(0, 7) === mm; });
      ms = sum(ml);
      if (ms > 0) monthsWithData++;
      rows += '<div class="month-row"><span>' + i + '月</span><span class="amt">' + (ms ? money(ms) : '—') + '</span></div>';
    }
    var avg = monthsWithData > 0 ? Math.round(total / monthsWithData) : 0;
    $('year-body').innerHTML =
      '<div class="stat-card"><div class="stat-sub">今年总花费</div><div class="stat-total">' + money(total) + '</div>' +
      '<div class="stat-sub">月均 ' + money(avg) + '（按有账的月份算） · 共 ' + list.length + ' 笔</div></div>' +
      '<div class="stat-card"><div class="section-title">按月</div>' + rows + '</div>' +
      '<div style="margin-top:14px">' + paySplitHTML(list) + '</div>' +
      categoryHTML(list);
  }
  $('year-prev').addEventListener('click', function () { yearAnchor -= 1; renderYear(); });
  $('year-next').addEventListener('click', function () { yearAnchor += 1; renderYear(); });

  // ---------- 页签 ----------
  document.querySelectorAll('.tabbar button').forEach(function (btn) {
    btn.addEventListener('click', function () {
      document.querySelectorAll('.tabbar button').forEach(function (b) { b.classList.toggle('on', b === btn); });
      ['day', 'week', 'month', 'year'].forEach(function (t) { $('view-' + t).hidden = t !== btn.dataset.tab; });
      renderAll();
    });
  });

  function renderAll() { renderDay(); renderWeek(); renderMonth(); renderYear(); }

  // ---------- 打字记账 / 手动记账 ----------
  function doType() {
    var v = $('type-input').value.trim();
    if (!v) return;
    $('type-input').value = '';
    submitText(v);
  }
  $('type-btn').addEventListener('click', doType);
  $('type-input').addEventListener('keydown', function (e) { if (e.key === 'Enter') doType(); });

  function fillCategorySelect(sel, val) {
    sel.innerHTML = '';
    CATEGORIES.forEach(function (c) {
      var o = document.createElement('option'); o.value = c; o.textContent = c;
      if (c === val) o.selected = true;
      sel.appendChild(o);
    });
  }
  function payToggleWire(boxId) {
    var box = $(boxId);
    box.querySelectorAll('button').forEach(function (b) {
      b.addEventListener('click', function () {
        box.querySelectorAll('button').forEach(function (x) { x.classList.toggle('on', x === b); });
      });
    });
    return {
      get: function () { var on = box.querySelector('button.on'); return on ? on.dataset.pay : 'mobile'; },
      set: function (v) { box.querySelectorAll('button').forEach(function (x) { x.classList.toggle('on', x.dataset.pay === v); }); }
    };
  }
  var manualPay = payToggleWire('m-pay');
  $('manual-toggle').addEventListener('click', function () {
    var f = $('manual-form');
    f.hidden = !f.hidden;
    if (!f.hidden) { $('m-date').value = viewDate; fillCategorySelect($('m-category'), '其他'); manualPay.set('mobile'); }
  });
  $('manual-form').addEventListener('submit', function (ev) {
    ev.preventDefault();
    var amt = parseFloat($('m-amount').value);
    if (!(amt > 0)) return;
    addExpense({
      amount: amt, note: $('m-note').value.trim(), category: $('m-category').value,
      payment: manualPay.get(), date: $('m-date').value || todayISO(), raw: ''
    });
    this.reset(); this.hidden = true;
  });

  // ---------- 编辑 ----------
  var editPay = payToggleWire('e-pay');
  function openEdit(id) {
    var e = expenses.find(function (x) { return x.id === id; });
    if (!e) return;
    editingId = id;
    $('e-amount').value = e.amount;
    $('e-note').value = e.note || '';
    fillCategorySelect($('e-category'), e.category);
    $('e-date').value = e.date;
    editPay.set(e.payment);
    $('e-raw').textContent = (e.raw ? '原话：「' + e.raw + '」 · ' : '') + fullTimeLabel(e.createdAt) + ' 录入';
    $('edit-mask').hidden = false;
  }
  $('e-cancel').addEventListener('click', function () { $('edit-mask').hidden = true; });
  $('e-delete').addEventListener('click', function () {
    expenses = expenses.filter(function (x) { return x.id !== editingId; });
    save(); $('edit-mask').hidden = true; renderAll(); toast('已删除');
  });
  $('edit-form').addEventListener('submit', function (ev) {
    ev.preventDefault();
    var e = expenses.find(function (x) { return x.id === editingId; });
    if (!e) return;
    var amt = parseFloat($('e-amount').value);
    if (!(amt > 0)) return;
    e.amount = amt; e.note = $('e-note').value.trim(); e.category = $('e-category').value;
    e.date = $('e-date').value || e.date; e.payment = editPay.get();
    save(); $('edit-mask').hidden = true; viewDate = e.date; renderAll(); toast('已改好');
  });

  // ---------- 没听出金额时补填 ----------
  var fillPay = payToggleWire('f-pay');
  function openFill(r) {
    fillParsed = r;
    $('f-raw').textContent = r.raw ? '你说的是：「' + r.raw + '」' : '';
    $('f-amount').value = '';
    $('f-note').value = r.note || '';
    fillCategorySelect($('f-category'), r.category);
    $('f-date').value = r.date;
    fillPay.set(r.payment);
    $('fill-mask').hidden = false;
    setTimeout(function () { $('f-amount').focus(); }, 50);
  }
  $('f-cancel').addEventListener('click', function () { $('fill-mask').hidden = true; });
  $('fill-form').addEventListener('submit', function (ev) {
    ev.preventDefault();
    var amt = parseFloat($('f-amount').value);
    if (!(amt > 0)) return;
    addExpense({
      amount: amt, note: $('f-note').value.trim(), category: $('f-category').value,
      payment: fillPay.get(), date: $('f-date').value || todayISO(), raw: fillParsed ? fillParsed.raw : ''
    });
    $('fill-mask').hidden = true;
  });

  // ---------- 按住说话 ----------
  var SR = (window.Capacitor && window.Capacitor.Plugins && window.Capacitor.Plugins.SpeechRecognition) || null;
  var WebSR = window.SpeechRecognition || window.webkitSpeechRecognition || null;
  var holding = false, banked = '', sessionText = '', srActive = false, webRec = null, permAsked = false;

  function liveText() {
    var t = (banked + (banked && sessionText ? ' ' : '') + sessionText).trim();
    $('mic-live').textContent = t ? '「' + t + '」' : '';
    return t;
  }
  function setStatus(s) { $('mic-status').textContent = s || ''; }

  // 原生插件路径
  function nativeStart() {
    if (!SR || !holding) return;
    SR.start({ language: 'zh-CN', partialResults: true, maxResults: 2, popup: false })
      .then(function () { srActive = true; })
      .catch(function () { srActive = false; if (holding) webStart(); });
  }
  function nativeBegin() {
    function go() { nativeStart(); }
    if (!permAsked) {
      permAsked = true;
      SR.checkPermissions().then(function (st) {
        if (st && st.speechRecognition === 'granted') go();
        else SR.requestPermissions().then(function (r) {
          if (r && r.speechRecognition === 'granted') go(); else { holding = false; setStatus('麦克风没有被允许'); }
        }).catch(go);
      }).catch(go);
    } else go();
  }
  if (SR) {
    SR.addListener('partialResults', function (data) {
      if (data && data.matches && data.matches.length) {
        sessionText = data.matches[0];
        liveText();
      }
    });
    SR.addListener('listeningState', function (st) {
      var listening = st && (st.status === 'started' || st.listening === true);
      if (!listening) {
        srActive = false;
        if (holding) { // 引擎自己断了：存好已听到的，立刻续听
          if (sessionText) { banked = (banked + ' ' + sessionText).trim(); sessionText = ''; liveText(); }
          setTimeout(nativeStart, 60);
        }
      } else srActive = true;
    });
  }

  // 浏览器 Web Speech 路径（兜底，主要供电脑调试）
  function webStart() {
    if (!WebSR || !holding) return;
    try {
      webRec = new WebSR();
      webRec.lang = 'zh-CN';
      webRec.interimResults = true;
      webRec.continuous = true;
      webRec.onresult = function (ev) {
        var txt = '';
        for (var i = 0; i < ev.results.length; i++) txt += ev.results[i][0].transcript;
        sessionText = txt; liveText();
      };
      webRec.onend = function () {
        if (holding) {
          if (sessionText) { banked = (banked + ' ' + sessionText).trim(); sessionText = ''; liveText(); }
          webStart();
        }
      };
      webRec.onerror = function (ev) {
        if (ev.error === 'not-allowed' || ev.error === 'audio-capture') { holding = false; setStatus('麦克风没有被允许'); }
      };
      webRec.start();
    } catch (e) {}
  }

  function pressStart(ev) {
    ev.preventDefault();
    if (holding) return;
    holding = true; banked = ''; sessionText = '';
    $('mic-btn').classList.add('recording');
    $('mic-hint').textContent = '正在听……松开就记账';
    setStatus(''); $('mic-live').textContent = '';
    if (SR) nativeBegin(); else webStart();
    if (!SR && !WebSR) { holding = false; setStatus('这个环境用不了语音，请用打字记账'); }
  }
  function pressEnd(ev) {
    if (ev) ev.preventDefault();
    if (!holding) return;
    holding = false;
    $('mic-btn').classList.remove('recording');
    $('mic-hint').textContent = '按住话筒说话，松开就记账';
    var finish = function () {
      var t = (banked + ' ' + sessionText).trim();
      banked = ''; sessionText = ''; $('mic-live').textContent = '';
      if (t) submitText(t); else setStatus('没听清，再试一次');
    };
    if (SR && srActive) {
      SR.stop().catch(function () {}).then(function () { setTimeout(finish, 120); });
    } else if (webRec) {
      try { webRec.stop(); } catch (e) {}
      setTimeout(finish, 120);
    } else finish();
  }
  var mic = $('mic-btn');
  mic.addEventListener('pointerdown', pressStart);
  mic.addEventListener('pointerup', pressEnd);
  mic.addEventListener('pointercancel', pressEnd);
  mic.addEventListener('pointerleave', function (e) { if (holding) pressEnd(e); });
  mic.addEventListener('contextmenu', function (e) { e.preventDefault(); });

  // ---------- 启动 ----------
  load();
  seedIfNeeded();
  renderAll();
})();
