/* 语音记账 · 自带版主逻辑（数据存本机 localStorage，不依赖任何服务器） */
(function () {
  'use strict';
  var P = window.LedgerParser;
  var CATEGORIES = P.CATEGORIES; // 语言无关的 key：food / transport / …
  var I = window.I18N;
  function T(key, vars) {                                 // 取当前语言的词条；有月份 m 就自动补上月份名 mon（英文 Dec）
    if (vars && vars.m != null && vars.mon == null) vars.mon = I.list('months_short')[vars.m - 1] || vars.m;
    return I.t(key, vars);
  }
  function cn(c) { return I.catName(c); }                 // 分类 key → 当前语言的显示名
  /* 11 个固定分类色：大乱斗调色、深色卡上能看清；避开状态用的金/琥珀（#F5B71E）和警戒红（#E8452A） */
  var CAT_COLORS = {
    food: '#FF8C42',
    transport: '#3D9BFF',
    shopping: '#C77DFF',
    water: '#2EC9C0',
    electricity: '#B6E85A',
    internet: '#7B6CFF',
    gas: '#E8A070',
    phone: '#F070C0',
    entertainment: '#5EDC7A',
    medical: '#FF9EC0',
    other: '#8FA0B8'
  };
  function catColor(c) { return CAT_COLORS[c] || CAT_COLORS.other; }
  function catDot(c) { return '<i class="cat-dot" style="background:' + catColor(c) + '" data-category="' + String(c).replace(/"/g,'') + '"></i>'; }
  function budgetStateTagHTML(spent, budget) {
    if (!(budget > 0)) return '';
    var level = budgetLevel(spent, budget);
    if (level === 'over') return '<span class="budget-state-tag is-over">' + T('b_state_over', { amt: money(spent - budget) }) + '</span>';
    if (level === 'warn') return '<span class="budget-state-tag is-warn">' + T('b_state_warn') + '</span>';
    return '';
  }

  var LS_KEY = 'voiceLedger.expenses.v1';
  var LS_SEED = 'voiceLedger.seeded.v1';
  var LS_BUDGET = 'voiceLedger.budget.v1';

  // ---------- 日期工具（本地时区） ----------
  function pad(n) { return (n < 10 ? '0' : '') + n; }
  function fmt(d) { return d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()); }
  function todayISO() { return fmt(new Date()); }
  function parseISO(iso) { var p = iso.split('-'); return new Date(+p[0], +p[1] - 1, +p[2]); }
  function addDays(iso, n) { var d = parseISO(iso); d.setDate(d.getDate() + n); return fmt(d); }
  function weekdayName(d) { return I.list('weekday_short')[d.getDay()]; }
  function dateLabel(iso) {
    var d = parseISO(iso);
    return T('date_fmt', { m: d.getMonth() + 1, d: d.getDate(), wd: weekdayName(d) });
  }
  function timeLabel(ms) {
    return new Intl.DateTimeFormat(I.locale, { timeZone: 'Asia/Tokyo', hour: '2-digit', minute: '2-digit', hourCycle: 'h23' }).format(new Date(ms));
  }
  function fullTimeLabel(ms) {
    return new Intl.DateTimeFormat(I.locale, { timeZone: 'Asia/Tokyo', month: 'numeric', day: 'numeric', hour: '2-digit', minute: '2-digit', hourCycle: 'h23' }).format(new Date(ms));
  }
  function money(n) { return '¥' + Math.round(n).toLocaleString('ja-JP'); }
  function uid() { return 'e' + Date.now().toString(36) + Math.random().toString(36).slice(2, 8); }

  // ---------- 数据 ----------
  var expenses = [];
  function save() { try { localStorage.setItem(LS_KEY, JSON.stringify(expenses)); } catch (e) {} }
  var loadOk = true; // [receipt] localStorage 读失败时不许清理照片库
  function load() {
    try { expenses = JSON.parse(localStorage.getItem(LS_KEY) || '[]'); } catch (e) { expenses = []; loadOk = false; }
    if (!Array.isArray(expenses)) expenses = [];
    // 旧版本把中文分类名直接存进账目：迁移成语言无关的 key（旧账照常可读，换语言不会丢分类）
    var migrated = false;
    expenses.forEach(function (e) {
      var k = I.catKey(e.category);
      if (CATEGORIES.indexOf(k) < 0) k = 'other';
      if (k !== e.category) { e.category = k; migrated = true; }
    });
    if (migrated && loadOk) save();
  }
  function seedIfNeeded() {
    if (localStorage.getItem(LS_SEED)) return;
    // 用户线上版已有的 4 笔账（录入时间为东京时间）
    var seed = [
      { amount: 500, category: 'electricity', date: '2026-12-02', payment: 'mobile', note: '', raw: '', createdAt: Date.parse('2026-12-02T20:38:00+09:00') },
      { amount: 500, category: 'food', date: '2026-12-02', payment: 'cash', note: '', raw: '', createdAt: Date.parse('2026-12-02T20:43:00+09:00') },
      { amount: 500, category: 'electricity', date: '2026-11-30', payment: 'mobile', note: '', raw: '', createdAt: Date.parse('2026-12-02T20:51:00+09:00') },
      { amount: 680, category: 'food', date: '2026-12-02', payment: 'mobile', note: '', raw: '', createdAt: Date.parse('2026-12-02T21:00:00+09:00') }
    ];
    seed.forEach(function (s, i) { s.id = 'seed' + (i + 1); expenses.push(s); });
    try { localStorage.setItem(LS_SEED, '1'); } catch (e) {}
    save();
  }

  // =====================================================================
  // [receipt] 收据照片：压缩 → 存 IndexedDB（账目 JSON 里只存照片 id，e.photos = ['p…']）
  // 拍照/相册：原生用 @capacitor/camera，没有插件（浏览器/没同步原生）就退回 <input type=file>
  // =====================================================================
  var PHOTO_MAX_EDGE = 1600, PHOTO_QUALITY = 0.7, PHOTO_MAX_COUNT = 6;
  var PHOTO_DB = 'voiceLedger.photos.v1', PHOTO_STORE = 'photos';
  var CAMERA_SVG = '<svg class="icon-camera" viewBox="0 0 24 24" width="16" height="16" aria-hidden="true" focusable="false"><path fill="currentColor" d="M9 3 7.2 5H5a3 3 0 0 0-3 3v9a3 3 0 0 0 3 3h14a3 3 0 0 0 3-3V8a3 3 0 0 0-3-3h-2.2L15 3H9zm3 5.5a4.5 4.5 0 1 1 0 9 4.5 4.5 0 0 1 0-9zm0 2a2.5 2.5 0 1 0 0 5 2.5 2.5 0 0 0 0-5z"/></svg>';
  var LIB_SVG = '<svg class="icon-camera" viewBox="0 0 24 24" width="16" height="16" aria-hidden="true" focusable="false"><path fill="currentColor" d="M5 3h14a3 3 0 0 1 3 3v12a3 3 0 0 1-3 3H5a3 3 0 0 1-3-3V6a3 3 0 0 1 3-3zm0 2a1 1 0 0 0-1 1v9.6l3.6-3.6a1.5 1.5 0 0 1 2.1 0l2.8 2.8 1.6-1.6a1.5 1.5 0 0 1 2.1 0L20 15.2V6a1 1 0 0 0-1-1H5zm10 2.2a1.8 1.8 0 1 1 0 3.6 1.8 1.8 0 0 1 0-3.6z"/></svg>';

  function esc(t) { return String(t).replace(/[&<>"']/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]; }); }
  function hasPhoto(e) { return !!(e && e.photos && e.photos.length); }
  function photoBadgeHTML(e) {
    var n = e.photos.length;
    return '<span class="photo-badge" role="img" title="' + esc(T('photo_badge_title')) + '" aria-label="' + esc(T('photo_badge_aria', { n: n })) + '">' + CAMERA_SVG + (n > 1 ? '<i>' + n + '</i>' : '') + '</span>';
  }
  function newPhotoId() { return 'p' + Date.now().toString(36) + Math.random().toString(36).slice(2, 8); }

  // ---- 照片库（IndexedDB；打不开就退到内存，并提示一次） ----
  var photoMem = {}, photoDbP = null, photoWarned = false;
  function photoDB() {
    if (photoDbP) return photoDbP;
    photoDbP = new Promise(function (resolve) {
      try {
        if (!window.indexedDB) { resolve(null); return; }
        var rq = indexedDB.open(PHOTO_DB, 1);
        rq.onupgradeneeded = function () { rq.result.createObjectStore(PHOTO_STORE, { keyPath: 'id' }); };
        rq.onsuccess = function () { resolve(rq.result); };
        rq.onerror = function () { resolve(null); };
        rq.onblocked = function () { resolve(null); };
      } catch (err) { resolve(null); }
    });
    try { if (navigator.storage && navigator.storage.persist) navigator.storage.persist(); } catch (err) {}
    return photoDbP;
  }
  function idbRun(db, mode, fn) {
    return new Promise(function (resolve, reject) {
      var tx = db.transaction(PHOTO_STORE, mode), st = tx.objectStore(PHOTO_STORE), out;
      try { out = fn(st); } catch (err) { reject(err); return; }
      tx.oncomplete = function () { resolve(out && out.result !== undefined ? out.result : undefined); };
      tx.onerror = tx.onabort = function () { reject(tx.error || new Error('idb')); };
    });
  }
  function photoPut(id, data) {
    return photoDB().then(function (db) {
      if (!db) { photoMem[id] = data; if (!photoWarned) { photoWarned = true; toast(T('photo_unsaved')); } return; }
      return idbRun(db, 'readwrite', function (st) { return st.put({ id: id, data: data, createdAt: Date.now() }); });
    });
  }
  function photoGet(id) {
    return photoDB().then(function (db) {
      if (!db) return photoMem[id] || null;
      return idbRun(db, 'readonly', function (st) { return st.get(id); }).then(function (r) { return r ? r.data : null; });
    }).catch(function () { return null; });
  }
  function photoDel(id) {
    delete photoMem[id];
    return photoDB().then(function (db) {
      if (db) return idbRun(db, 'readwrite', function (st) { return st.delete(id); });
    }).catch(function () {});
  }
  function photoKeys() {
    return photoDB().then(function (db) {
      if (!db) return Object.keys(photoMem);
      return idbRun(db, 'readonly', function (st) { return st.getAllKeys(); });
    }).catch(function () { return []; });
  }
  function dropEntryPhotos(e) { (e && e.photos || []).forEach(photoDel); }
  // 启动时清掉没有任何账目引用的照片（账目没读成功时绝不清）
  function sweepOrphanPhotos() {
    if (!loadOk) return;
    var used = {};
    expenses.forEach(function (e) { (e.photos || []).forEach(function (id) { used[id] = 1; }); });
    photoKeys().then(function (keys) { (keys || []).forEach(function (k) { if (!used[k]) photoDel(k); }); });
  }

  // ---- 压缩：最长边 1600px，JPEG 0.7 ----
  function compressImage(src, maxEdge, quality) {
    return new Promise(function (resolve, reject) {
      var img = new Image();
      img.onload = function () {
        var w = img.naturalWidth, h = img.naturalHeight;
        if (!w || !h) { reject(new Error('empty')); return; }
        var k = Math.min(1, (maxEdge || PHOTO_MAX_EDGE) / Math.max(w, h));
        var cw = Math.max(1, Math.round(w * k)), ch = Math.max(1, Math.round(h * k));
        var c = document.createElement('canvas'); c.width = cw; c.height = ch;
        var ctx = c.getContext('2d');
        ctx.fillStyle = '#fff'; ctx.fillRect(0, 0, cw, ch);
        ctx.drawImage(img, 0, 0, cw, ch);
        try { resolve(c.toDataURL('image/jpeg', quality || PHOTO_QUALITY)); } catch (err) { reject(err); }
      };
      img.onerror = function () { reject(new Error('decode')); };
      img.src = src;
    });
  }
  function compressFile(file) {
    var url = URL.createObjectURL(file);
    return compressImage(url).then(function (d) { URL.revokeObjectURL(url); return d; }, function (err) { URL.revokeObjectURL(url); throw err; });
  }

  // ---- 选照片：原生 Camera 插件（getPhoto，Capacitor 8 仍支持）或文件输入 ----
  function nativeCamera() {
    var C = window.Capacitor;
    try {
      if (C && C.Plugins && C.Plugins.Camera && (!C.isNativePlatform || C.isNativePlatform())) return C.Plugins.Camera;
    } catch (err) {}
    return null;
  }

  // ---- 照片字段（每日手动表单 / 补填 / 编辑 三处共用）----
  // items: [{ id, data|null, isNew }]；点「记上/保存」才真正写库，取消就丢掉
  function PhotoField(rootId) {
    var root = $(rootId);
    var items = [], origIds = [], pendingIdx = -1, busy = false;
    var self = { items: items, onChange: null };
    root.className = (root.className ? root.className + ' ' : '') + 'photo-field';
    root.innerHTML =
      '<div class="photo-field-head"><span class="photo-field-title">' + CAMERA_SVG + ' <span data-i18n="photo_field_title"></span></span><span class="photo-field-status" id="' + rootId + '-status"></span></div>' +
      '<div class="photo-thumbs" id="' + rootId + '-thumbs"></div>' +
      '<div class="photo-actions">' +
      '<button type="button" class="ghost-btn photo-btn" id="' + rootId + '-cam">' + CAMERA_SVG + ' <span data-i18n="photo_cam"></span></button>' +
      '<button type="button" class="ghost-btn photo-btn" id="' + rootId + '-lib">' + LIB_SVG + ' <span data-i18n="photo_lib"></span></button>' +
      '</div>' +
      '<input type="file" accept="image/*" capture="environment" hidden id="' + rootId + '-cam-input">' +
      '<input type="file" accept="image/*" hidden id="' + rootId + '-lib-input">';
    I.apply(root);
    var thumbs = $(rootId + '-thumbs'), status = $(rootId + '-status');
    var inputs = { camera: $(rootId + '-cam-input'), library: $(rootId + '-lib-input') };

    function setStatus(t) { status.textContent = t || ''; }
    function changed() { render(); if (self.onChange) self.onChange(); }
    function render() {
      thumbs.innerHTML = '';
      items.forEach(function (it, i) {
        var d = document.createElement('div');
        d.className = 'photo-thumb';
        d.innerHTML = '<img alt="' + esc(T('photo_alt', { n: i + 1 })) + '"><button type="button" class="photo-thumb-del" aria-label="' + esc(T('photo_del_aria')) + '">×</button>';
        var img = d.querySelector('img');
        function show(data) { if (data) img.src = data; else { d.classList.add('missing'); img.removeAttribute('src'); d.insertAdjacentHTML('afterbegin', '<span class="photo-missing">' + esc(T('photo_missing')) + '</span>'); } }
        if (it.data) show(it.data);
        else photoGet(it.id).then(function (data) { it.data = data; show(data); });
        img.addEventListener('click', function () { openViewer(self, i); });
        d.querySelector('.photo-thumb-del').addEventListener('click', function () { items.splice(i, 1); changed(); });
        thumbs.appendChild(d);
      });
      var full = items.length >= PHOTO_MAX_COUNT;
      $(rootId + '-cam').hidden = full && pendingIdx < 0; $(rootId + '-lib').hidden = full && pendingIdx < 0;
      root.classList.toggle('has-items', items.length > 0);
    }
    function apply(data) {
      if (!data) return;
      var it = { id: newPhotoId(), data: data, isNew: true };
      if (pendingIdx >= 0 && pendingIdx < items.length) items[pendingIdx] = it; else if (items.length < PHOTO_MAX_COUNT) items.push(it);
      pendingIdx = -1; changed();
    }
    function fail(err) {
      var m = String(err && err.message || err || '');
      if (/cancel/i.test(m)) return;           // 用户点了取消
      if (/denied|permission|authori/i.test(m)) toast(T('photo_perm'));
      else toast(T('photo_read_fail'));
    }
    // source: 'camera' | 'library'；replaceIdx: 换掉第几张（-1 = 新增）
    self.request = function (source, replaceIdx) {
      if (busy) return;
      pendingIdx = replaceIdx == null ? -1 : replaceIdx;
      if (pendingIdx < 0 && items.length >= PHOTO_MAX_COUNT) { toast(T('photo_max', { n: PHOTO_MAX_COUNT })); return; }
      var cam = nativeCamera();
      if (cam) {
        busy = true; setStatus(T('photo_busy'));
        cam.getPhoto({
          quality: 85, resultType: 'dataUrl', source: source === 'camera' ? 'CAMERA' : 'PHOTOS',
          width: PHOTO_MAX_EDGE, height: PHOTO_MAX_EDGE, correctOrientation: true, saveToGallery: false, allowEditing: false,
          promptLabelHeader: T('cam_prompt_header'), promptLabelPhoto: T('cam_prompt_photo'), promptLabelPicture: T('cam_prompt_picture'), promptLabelCancel: T('cancel')
        }).then(function (r) { return compressImage(r.dataUrl); })
          .then(apply, function (err) { pendingIdx = -1; fail(err); })
          .then(function () { busy = false; setStatus(''); });
      } else {
        inputs[source].value = '';
        inputs[source].click();
      }
    };
    ['camera', 'library'].forEach(function (src) {
      inputs[src].addEventListener('change', function () {
        var f = inputs[src].files && inputs[src].files[0];
        if (!f) { pendingIdx = -1; return; }
        busy = true; setStatus(T('photo_busy'));
        compressFile(f).then(apply, function (err) { pendingIdx = -1; fail(err); })
          .then(function () { busy = false; setStatus(''); inputs[src].value = ''; });
      });
    });
    $(rootId + '-cam').addEventListener('click', function () { self.request('camera'); });
    $(rootId + '-lib').addEventListener('click', function () { self.request('library'); });

    self.setIds = function (ids) {
      items.length = 0; origIds = (ids || []).slice();
      origIds.forEach(function (id) { items.push({ id: id, data: null, isNew: false }); });
      pendingIdx = -1; setStatus(''); render();
    };
    self.clear = function () { items.length = 0; origIds = []; pendingIdx = -1; setStatus(''); render(); };
    self.count = function () { return items.length; };
    self.remove = function (i) { items.splice(i, 1); changed(); };
    // 写库：新照片入库、被删掉的原照片出库；返回要存进账目的 id 列表
    self.commit = function () {
      var keep = items.map(function (it) { return it; });
      var failed = 0;
      var puts = keep.map(function (it) {
        if (!it.isNew) return Promise.resolve(it.id);
        return photoPut(it.id, it.data).then(function () { it.isNew = false; return it.id; }, function () { failed++; return null; });
      });
      return Promise.all(puts).then(function (ids) {
        ids = ids.filter(Boolean);
        origIds.forEach(function (id) { if (ids.indexOf(id) < 0) photoDel(id); });
        origIds = ids.slice();
        if (failed) toast(T('photo_save_fail', { n: failed }));
        return ids;
      });
    };
    render();
    return self;
  }
  function focusPhotoField(f) {
    var el = f && f.root;
    if (!el) return;
    el.classList.add('flash');
    setTimeout(function () { el.classList.remove('flash'); }, 1600);
    try { el.scrollIntoView({ block: 'center', behavior: 'smooth' }); } catch (err) {}
  }
  var manualPhoto = PhotoField('m-photo'); manualPhoto.root = $('m-photo');
  var editPhoto = PhotoField('e-photo'); editPhoto.root = $('e-photo');
  var fillPhoto = PhotoField('f-photo'); fillPhoto.root = $('f-photo');

  // ---- 全屏看照片：双指捏合 / 双击放大 / 拖动；可换、可删 ----
  var vw = { field: null, idx: 0, s: 1, x: 0, y: 0 };
  function viewerApply() {
    $('pv-img').style.transform = 'translate(' + vw.x + 'px,' + vw.y + 'px) scale(' + vw.s + ')';
    $('pv-stage').classList.toggle('zoomed', vw.s > 1.02);
  }
  function viewerReset() { vw.s = 1; vw.x = 0; vw.y = 0; viewerApply(); }
  function viewerRender() {
    var f = vw.field; if (!f) return;
    if (!f.items.length) { closeViewer(); return; }
    if (vw.idx >= f.items.length) vw.idx = f.items.length - 1;
    var it = f.items[vw.idx], n = f.items.length;
    $('pv-count').textContent = (vw.idx + 1) + ' / ' + n;
    $('pv-prev').hidden = $('pv-next').hidden = n < 2;
    $('pv-img').removeAttribute('src');
    var want = it;
    function show(d) { if (f.items[vw.idx] === want && d) $('pv-img').src = d; }
    if (it.data) show(it.data); else photoGet(it.id).then(function (d) { it.data = d; show(d); });
    viewerReset();
  }
  function openViewer(field, idx) {
    vw.field = field; vw.idx = idx;
    field.onChange = function () { if (vw.field === field && !$('photo-viewer').hidden) viewerRender(); };
    $('photo-viewer').hidden = false;
    viewerRender();
  }
  function closeViewer() {
    $('photo-viewer').hidden = true;
    if (vw.field) vw.field.onChange = null;
    vw.field = null;
  }
  $('pv-close').addEventListener('click', closeViewer);
  $('pv-prev').addEventListener('click', function () { vw.idx = (vw.idx + vw.field.items.length - 1) % vw.field.items.length; viewerRender(); });
  $('pv-next').addEventListener('click', function () { vw.idx = (vw.idx + 1) % vw.field.items.length; viewerRender(); });
  $('pv-del').addEventListener('click', function () { if (vw.field) vw.field.remove(vw.idx); });
  $('pv-cam').addEventListener('click', function () { if (vw.field) vw.field.request('camera', vw.idx); });
  $('pv-lib').addEventListener('click', function () { if (vw.field) vw.field.request('library', vw.idx); });
  document.addEventListener('keydown', function (e) { if (e.key === 'Escape' && !$('photo-viewer').hidden) closeViewer(); });
  (function wireViewerGestures() {
    var st = $('pv-stage'), t0 = null, lastTap = 0;
    function dist(a, b) { return Math.sqrt(Math.pow(a.clientX - b.clientX, 2) + Math.pow(a.clientY - b.clientY, 2)); }
    function clampScale(s) { return Math.max(1, Math.min(6, s)); }
    st.addEventListener('touchstart', function (ev) {
      if (ev.touches.length === 2) { t0 = { pinch: true, d: dist(ev.touches[0], ev.touches[1]), s: vw.s }; }
      else if (ev.touches.length === 1) {
        var now = Date.now();
        if (now - lastTap < 300) { if (vw.s > 1.02) viewerReset(); else { vw.s = 2.5; vw.x = 0; vw.y = 0; viewerApply(); } lastTap = 0; t0 = null; return; }
        lastTap = now;
        t0 = { pinch: false, x: ev.touches[0].clientX, y: ev.touches[0].clientY, ox: vw.x, oy: vw.y };
      }
    }, { passive: true });
    st.addEventListener('touchmove', function (ev) {
      if (!t0) return;
      ev.preventDefault();
      if (t0.pinch && ev.touches.length === 2) { vw.s = clampScale(t0.s * dist(ev.touches[0], ev.touches[1]) / t0.d); if (vw.s <= 1.02) { vw.x = 0; vw.y = 0; } viewerApply(); }
      else if (!t0.pinch && ev.touches.length === 1 && vw.s > 1.02) { vw.x = t0.ox + ev.touches[0].clientX - t0.x; vw.y = t0.oy + ev.touches[0].clientY - t0.y; viewerApply(); }
    }, { passive: false });
    st.addEventListener('touchend', function (ev) { if (ev.touches.length === 0) { t0 = null; if (vw.s <= 1.02) viewerReset(); } else if (ev.touches.length === 1) { t0 = { pinch: false, x: ev.touches[0].clientX, y: ev.touches[0].clientY, ox: vw.x, oy: vw.y }; } });
    st.addEventListener('dblclick', function () { if (vw.s > 1.02) viewerReset(); else { vw.s = 2.5; viewerApply(); } });
    st.addEventListener('wheel', function (ev) { ev.preventDefault(); vw.s = clampScale(vw.s * (ev.deltaY < 0 ? 1.2 : 1 / 1.2)); if (vw.s <= 1.02) { vw.x = 0; vw.y = 0; } viewerApply(); }, { passive: false });
  })();

  // ---- 周/月统计里的账目清单（带照片的账有相机标记；可只看有照片的）----
  var photoOnly = { week: false, month: false };
  function rangeListHTML(scope, list) {
    var withPhoto = list.filter(hasPhoto).length;
    var only = photoOnly[scope] && withPhoto > 0;
    if (!withPhoto) photoOnly[scope] = false;
    var shown = list.slice().sort(function (a, b) { return a.date < b.date ? 1 : a.date > b.date ? -1 : b.createdAt - a.createdAt; })
      .filter(function (e) { return !only || hasPhoto(e); });
    var rows = shown.map(function (e) {
      var d = parseISO(e.date);
      return '<div class="range-entry' + (hasPhoto(e) ? ' has-photo' : '') + '" role="button" tabindex="0" data-open-entry="' + esc(e.id) + '">' +
        '<div class="range-entry-date">' + (d.getMonth() + 1) + '/' + d.getDate() + '</div>' +
        '<div class="entry-main"><div class="entry-note">' + esc(e.note || cn(e.category)) + '</div><div class="entry-sub"><span class="cat-tag">' + catDot(e.category) + esc(cn(e.category)) + '</span></div></div>' +
        (hasPhoto(e) ? photoBadgeHTML(e) : '') +
        '<div class="entry-amount">' + money(e.amount) + '</div></div>';
    }).join('');
    var chip = withPhoto ? '<button type="button" class="photo-filter-chip' + (only ? ' on' : '') + '" data-photo-filter="' + scope + '" aria-pressed="' + only + '">' + CAMERA_SVG + T('photo_filter', { n: withPhoto }) + '</button>' : '';
    return '<div class="stat-card range-list" id="' + scope + '-entries"><div class="range-list-head"><div class="section-title">' + (scope === 'week' ? T('range_week') : T('range_month')) + T('range_total', { n: list.length }) + '</div>' + chip + '</div>' +
      (rows || '<div class="empty-tip">' + T(list.length ? 'range_empty_photo' : 'range_empty') + '</div>') + '</div>';
  }
  function bindRangeList(container) {
    container.addEventListener('click', function (ev) {
      var chip = ev.target.closest('[data-photo-filter]');
      if (chip && container.contains(chip)) { var sc = chip.getAttribute('data-photo-filter'); photoOnly[sc] = !photoOnly[sc]; if (sc === 'week') renderWeek(); else renderMonth(); return; }
      var row = ev.target.closest('[data-open-entry]');
      if (row && container.contains(row)) openEdit(row.getAttribute('data-open-entry'));
    });
    container.addEventListener('keydown', function (ev) {
      if (ev.key !== 'Enter' && ev.key !== ' ') return;
      var row = ev.target.closest && ev.target.closest('[data-open-entry]');
      if (row) { ev.preventDefault(); openEdit(row.getAttribute('data-open-entry')); }
    });
  }

  // ---------- 预算数据 ----------
  var budgets = { monthly: null, categories: {} };
  function loadBudgets() {
    budgets = { monthly: null, categories: {} };
    try {
      var raw = JSON.parse(localStorage.getItem(LS_BUDGET) || 'null');
      if (!raw || typeof raw !== 'object') return;
      if (typeof raw.monthly === 'number' && raw.monthly > 0) budgets.monthly = raw.monthly;
      if (raw.categories && typeof raw.categories === 'object') {
        var legacy = false;
        Object.keys(raw.categories).forEach(function (k) {
          var v = +raw.categories[k];
          var nk = I.catKey(k);          // 旧版本用中文名做 key → 迁移
          if (nk !== k) legacy = true;
          if (v > 0 && CATEGORIES.indexOf(nk) >= 0) budgets.categories[nk] = v;
        });
        if (legacy) saveBudgets();
      }
    } catch (e) { budgets = { monthly: null, categories: {} }; }
  }
  function saveBudgets() {
    var out = { monthly: budgets.monthly, categories: budgets.categories };
    try { localStorage.setItem(LS_BUDGET, JSON.stringify(out)); } catch (e) {}
  }
  function hasAnyBudget() {
    if (budgets.monthly) return true;
    var k;
    for (k in budgets.categories) {
      if (Object.prototype.hasOwnProperty.call(budgets.categories, k) && budgets.categories[k] > 0) return true;
    }
    return false;
  }
  function catBudgetOf(name) {
    var v = budgets.categories[name];
    return (typeof v === 'number' && v > 0) ? v : null;
  }
  function monthSum(ym, category) {
    return sum(expenses.filter(function (e) {
      if (!e.date || e.date.slice(0, 7) !== ym) return false;
      return category ? e.category === category : true;
    }));
  }
  function remainingDaysInclToday(iso) {
    var d = parseISO(iso);
    var last = new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate();
    return last - d.getDate() + 1;
  }
  function budgetLevel(spent, budget) {
    if (!(budget > 0)) return 'ok';
    var pct = spent / budget;
    if (pct > 1) return 'over';
    if (pct >= 0.8) return 'warn';
    return 'ok';
  }
  function budgetPct(spent, budget) {
    if (!(budget > 0)) return 0;
    return Math.round(spent / budget * 100);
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
  function toast(text, undoId, photoId) {
    $('toast-text').textContent = text;
    lastAddedId = undoId || null;
    lastPhotoId = photoId || null; // [receipt] 记完账后给「加照片」用
    $('toast-undo').hidden = !undoId;
    $('toast-photo').hidden = !photoId;
    $('toast').hidden = false;
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () { $('toast').hidden = true; }, photoId ? 8000 : 4500);
  }
  window.LedgerToast = function (text) { toast(text); };   // 备忘提醒等外部模块共用
  var lastPhotoId = null;
  $('toast-undo').addEventListener('click', function () {
    if (lastAddedId) {
      var gone = expenses.filter(function (e) { return e.id === lastAddedId; });
      expenses = expenses.filter(function (e) { return e.id !== lastAddedId; });
      gone.forEach(dropEntryPhotos);
      save(); renderAll();
      if (window.VoicePack) VoicePack.play('undo');
    }
    $('toast').hidden = true;
  });
  $('toast-photo').addEventListener('click', function () {
    var id = lastPhotoId;
    $('toast').hidden = true;
    if (id) { openEdit(id); focusPhotoField(editPhoto); }
  });

  // ---------- 预算提醒 toast（只在越过 80%/100% 时出现，与记账 toast 分开） ----------
  var budgetToastTimer = null, budgetToastQueue = [], budgetToastShowing = false;
  function showBudgetToast(text) {
    if (text) budgetToastQueue.push(text);
    if (budgetToastShowing) return;
    var next = budgetToastQueue.shift();
    if (!next) return;
    budgetToastShowing = true;
    $('budget-toast-text').textContent = next;
    $('budget-toast').hidden = false;
    clearTimeout(budgetToastTimer);
    budgetToastTimer = setTimeout(function () {
      $('budget-toast').hidden = true;
      budgetToastShowing = false;
      if (budgetToastQueue.length) showBudgetToast();
    }, 4200);
  }
  function crossingsFor(spentBefore, spentAfter, budget) {
    if (!(budget > 0)) return [];
    var before = spentBefore / budget, after = spentAfter / budget;
    var out = [];
    if (before < 0.8 && after >= 0.8 && after <= 1) out.push({ kind: '80', pct: Math.round(after * 100) });
    if (before <= 1 && after > 1) out.push({ kind: '100', pct: Math.round(after * 100) });
    if (out.length === 2) out = [out[1]]; // 一笔同时越过 80 和 100，只提示超预算
    return out;
  }
  function emitBudgetToasts(ym, category, beforeTotal, afterTotal, beforeCat, afterCat) {
    var i, c, list;
    list = crossingsFor(beforeTotal, afterTotal, budgets.monthly);
    for (i = 0; i < list.length; i++) {
      c = list[i];
      if (c.kind === '100') showBudgetToast(T('b_toast_over'));
      else showBudgetToast(T('b_toast_warn', { pct: c.pct }));
    }
    list = crossingsFor(beforeCat, afterCat, catBudgetOf(category));
    for (i = 0; i < list.length; i++) {
      c = list[i];
      if (c.kind === '100') showBudgetToast(T('b_toast_cat_over', { cat: cn(category) }));
      else showBudgetToast(T('b_toast_cat_warn', { cat: cn(category), pct: c.pct }));
    }
  }
  function checkBudgetAfterChange(ym, category, beforeTotal, beforeCat) {
    emitBudgetToasts(ym, category, beforeTotal, monthSum(ym), beforeCat, monthSum(ym, category));
  }

  // ---------- 好评弹窗（第 2/4/6 天；原生才有，网页永远没有） ----------
  function reviewBlockedReason() {
    var ids = ['paywall-mask', 'pw-settings-mask', 'edit-mask', 'fill-mask', 'budget-mask', 'scan-mask', 'photo-viewer', 'budget-toast'];
    for (var i = 0; i < ids.length; i++) { var el = $(ids[i]); if (el && !el.hidden) return ids[i]; }
    if (holding || srActive) return 'recording';
    if (document.hidden) return 'hidden';
    return '';
  }
  var review = (window.LedgerReview) ? window.LedgerReview.create({
    storage: {
      get: function (k) { try { return localStorage.getItem(k); } catch (e) { return null; } },
      set: function (k, v) { try { localStorage.setItem(k, v); } catch (e) {} }
    },
    native: function () { return ledgerNative(); },
    isBlocked: reviewBlockedReason
  }) : null;
  if (review) review.recordFirstLaunch();   // 第一次打开 = 第 1 天；这里只记日期，不弹

  // ---------- 订阅 / 付费墙 ----------
  var APP_VERSION = '1.0';
  var PRODUCT_ID = LedgerAccess.PRODUCT_ID;
  function ledgerNative() {
    var C = window.Capacitor;
    try {
      if (C && C.Plugins && C.Plugins.LedgerNative && (!C.isNativePlatform || C.isNativePlatform())) return C.Plugins.LedgerNative;
    } catch (err) {}
    return null;
  }
  var LN = ledgerNative();
  var access = LedgerAccess.create({
    local: {
      get: function (k) { try { return localStorage.getItem(k); } catch (e) { return null; } },
      set: function (k, v) { try { localStorage.setItem(k, v); } catch (e) {} },
      remove: function (k) { try { localStorage.removeItem(k); } catch (e) {} }
    },
    keychain: LN ? {
      get: function (k) { return LN.keychainGet({ key: k }).then(function (r) { return r && typeof r.value === 'string' ? r.value : null; }); },
      set: function (k, v) { return LN.keychainSet({ key: k, value: v }); }
    } : null,
    store: LN ? { entitlement: function (id) { return LN.storeEntitlement({ id: id }); } } : null
  });
  access.initSync();

  var pwProduct = null, pwPriceFailed = false, pwPriceLoading = false, pwBusy = false;
  function trialDays() { return (pwProduct && pwProduct.introEligible && pwProduct.introFreeDays) || 0; }
  function leftText(st) {   // 向上取整到小时
    var th = Math.ceil(st.msLeft / 3600000), d = Math.floor(th / 24), h = th % 24;
    if (th <= 1) return T('trial_left_soon');
    if (d > 0 && h > 0) return T('trial_left_dh', { d: d, h: h });
    if (d > 0) return T('trial_left_d', { d: d });
    return T('trial_left_h', { h: h });
  }
  function refreshTrialUI() {
    var st = access.status(), s = st.state;
    var badge = $('trial-badge');
    var active = s === 'active' && !st.debug;
    badge.hidden = active;                // 徽章在顶栏标题下面（同一行高度内）；正式订阅后隐藏，顶栏干净、不留空位
    badge.classList.toggle('ended', s === 'none' || s === 'expired' || s === 'retry' || s === 'grace');
    var n = trialDays() || 3;
    var txt = { none: T('sub_badge_none', { n: n }), expired: T('sub_badge_expired'), retry: T('sub_badge_retry'), grace: T('sub_badge_grace'),
      trial: T('sub_badge_trial', { left: leftText(st) }), cancelled: T('sub_badge_cancelled', { left: leftText(st) }), active: '' }[s];
    $('trial-badge-text').textContent = txt;
    if (!$('paywall-mask').hidden && !$('pw-main').hidden) renderPaywall();
  }
  function pwMsg(key) { $('pw-msg').textContent = key ? T(key) : ''; }
  function renderPaywall() {
    var st = access.status(), s = st.state;
    var sub = !st.locked;                 // 订阅 / 试用 / 已取消但未到期 / 宽限期
    var titleKey = { none: 'pw_title_none', expired: 'pw_title_expired', retry: 'pw_title_retry' }[s] || 'pw_title_sub';
    $('pw-title').textContent = T(titleKey);
    var subKey = { none: 'pw_sub_none', expired: 'pw_sub_expired', retry: 'pw_sub_retry', trial: 'pw_sub_trial', active: 'pw_sub_active', cancelled: 'pw_sub_cancelled', grace: 'pw_sub_grace' }[s];
    var days = trialDays() || 3;
    $('pw-sub').textContent = T(subKey, { n: days, left: leftText(st) });
    var buy = $('pw-buy');
    buy.hidden = sub;                     // 已订阅 / 试用中：隐藏订阅按钮，状态说明 + 齿轮（设置里才有管理和恢复）
    $('pw-fine').hidden = sub;
    // Guideline 3.1.2(c)：实际扣款金额必须是最醒目的价格元素，免费试用只能从属显示
    var priceBox = $('pw-price');
    if (priceBox) {
      priceBox.hidden = sub || !pwProduct;
      if (!sub && pwProduct) {
        $('pw-price-main').textContent = T('pw_price_main', { price: pwProduct.displayPrice });
        $('pw-price-note').textContent = trialDays() > 0 ? T('pw_trial_note', { n: trialDays() }) : T('pw_autorenew_note');
      }
    }
    if (!sub) {
      var intro = trialDays() > 0;
      if (pwBusy) buy.textContent = T('pw_busy');
      else if (pwProduct) buy.textContent = T('pw_cta_sub', { price: pwProduct.displayPrice });
      else if (pwPriceFailed) buy.textContent = T('pw_price_retry');
      else buy.textContent = T('pw_price_loading');
      buy.disabled = pwBusy || (!pwProduct && !pwPriceFailed);
      $('pw-fine').textContent = !pwProduct ? '' : (intro ? T('pw_fine_trial', { n: trialDays(), price: pwProduct.displayPrice }) : T('pw_fine_sub', { price: pwProduct.displayPrice }));
    }
    if ($('pw-restore')) $('pw-restore').disabled = pwBusy;
    if ($('pw-manage')) $('pw-manage').disabled = pwBusy;
  }
  function loadPrice() {
    if (pwProduct || pwPriceLoading) return;
    if (!LN) { pwPriceFailed = true; renderPaywall(); return; }
    pwPriceLoading = true; pwPriceFailed = false; renderPaywall();
    LN.storeProducts({ ids: [PRODUCT_ID] }).then(function (r) {
      var p = r && r.products && r.products[0];
      if (p) pwProduct = p; else pwPriceFailed = true;
    }, function () { pwPriceFailed = true; }).then(function () { pwPriceLoading = false; refreshTrialUI(); renderPaywall(); });
  }
  function openPaywall() {
    $('pw-main').hidden = false; $('pw-thanks').hidden = true;
    pwMsg(''); pwBusy = false;
    renderPaywall();
    $('paywall-mask').hidden = false;
    loadPrice();
  }
  function closePaywall() { $('paywall-mask').hidden = true; closeSettings(); }
  function onSubscribed(info) {           // 购买 / 恢复 / 外部事件之后：更新状态，显示感谢页
    pwBusy = false;
    return access.apply(info).then(function () {
      refreshTrialUI();
      var st = access.status();
      if (st.locked) { pwMsg('pw_err'); renderPaywall(); return; }
      $('pw-thanks-body').textContent = T(st.isTrial ? 'pw_thanks_trial' : 'pw_thanks_body');
      $('pw-main').hidden = true; $('pw-thanks').hidden = false;
      $('paywall-mask').hidden = false;
    });
  }
  function psMsg(key) { $('ps-msg').textContent = key ? T(key) : ''; }
  // ---------- 邀请好友（设置面板里）：规则在服务器；没配置服务器时只显示「准备中」，不做任何本地解锁/购买 ----------
  var invClient = LedgerInvite.createClient(function () {
    var c = (global_cfg() || {});
    if (c.getSignedTransaction) return c.getSignedTransaction();
    return LN && LN.storeEntitlement ? LN.storeEntitlement({ id: PRODUCT_ID }).then(function (r) { return r && r.signedTransaction; }) : null;
  });
  function global_cfg() { return window.LedgerInviteConfig; }
  var invSrv = null, invTimer = null;
  function invPaid() {   // 真的扣过钱：订阅有效、不是免费试用（试用 / 未订阅 / 已到期 都是灰的）
    var st = access.status();
    return !st.isTrial && (st.realState === 'active' || st.realState === 'cancelled' || st.realState === 'grace');
  }
  function renderInvite() {
    // 提前加载分享卡片要用的图标和小猫，点「分享」时能马上弹出分享面板
    try { if (invPaid() && invSrv && typeof invSrv === 'object') loadInviteArt(); } catch (e) {}
    LedgerInvite.render($('invite-box'), { paid: invPaid(), srv: invSrv, now: Date.now(), lang: I.lang }, T);
  }
  function invMsg(key) { var e = $('inv-msg'); if (e) e.textContent = key ? T(key) : ''; }
  // 邀请码分享：iOS 系统分享面板里，微信不收「纯文字」，会提示「不支持的分享类型，无法分享到微信」。
  // 所以把原来的邀请文字（原文不改）和 App 图标、App Store 上的名字画成一张图片再分享；微信、LINE、信息、邮件都收图片。
  // 画图或文件分享不可用时，退回原来的纯文字分享。
  // App Store 实际名称：ja = にゃんこ家計簿，zh-Hans = 喵喵爱记账；没有英文商店名，英文界面显示主语言（日本）的商店名，方便朋友搜索下载。
  var INVITE_STORE = {
    zh: { name: '喵喵爱记账', search: '在 App Store 搜索「喵喵爱记账」' },
    ja: { name: 'にゃんこ家計簿', search: 'App Store で「にゃんこ家計簿」を検索' },
    en: { name: 'にゃんこ家計簿', search: 'Search “にゃんこ家計簿” on the App Store' }
  };
  var inviteArt = null;
  function loadInviteArt() {
    if (inviteArt && !inviteArt.failed) return inviteArt;
    var src = { icon: 'assets/invite_app_icon.png', cat: 'assets/kitten_ledger.webp', paper: 'assets/card.webp' };
    var st = { img: {}, done: false, failed: false, promise: null };
    inviteArt = st;
    st.promise = Promise.all(Object.keys(src).map(function (k) {
      return new Promise(function (resolve) {
        var im = new Image();
        im.onload = function () { st.img[k] = im; resolve(); };
        im.onerror = function () { st.failed = true; resolve(); };
        im.src = src[k];
      });
    })).then(function () { st.done = true; return st; });
    return st;
  }
  function inviteCardFile(txt, code) {
    try {
      if (typeof File !== 'function') return null;
      var art = loadInviteArt();
      if (!art.img.icon) return null;
      var lang = (I && I.lang) || 'zh';
      if (!INVITE_STORE[lang]) lang = 'zh';
      var store = INVITE_STORE[lang];
      var W = 1080, H = 1480, c = document.createElement('canvas');
      c.width = W; c.height = H;
      var g = c.getContext && c.getContext('2d');
      if (!g || !c.toDataURL) return null;
      var font = lang === 'ja'
        ? '-apple-system, "Hiragino Sans", "Hiragino Maru Gothic ProN", "Noto Sans CJK JP", sans-serif'
        : '-apple-system, "PingFang SC", "Hiragino Sans GB", "Noto Sans CJK SC", "Noto Sans SC", sans-serif';

      function rr(x, y, w, h, r) {
        g.beginPath();
        g.moveTo(x + r, y);
        g.lineTo(x + w - r, y); g.arcTo(x + w, y, x + w, y + r, r);
        g.lineTo(x + w, y + h - r); g.arcTo(x + w, y + h, x + w - r, y + h, r);
        g.lineTo(x + r, y + h); g.arcTo(x, y + h, x, y + h - r, r);
        g.lineTo(x, y + r); g.arcTo(x, y, x + r, y, r);
        g.closePath();
      }
      function setFont(size, weight) { g.font = (weight || 700) + ' ' + size + 'px ' + font; }
      function text(s, x, y, size, color, weight, maxW) {
        setFont(size, weight);
        while (maxW && g.measureText(s).width > maxW && size > 20) { size -= 2; setFont(size, weight); }
        g.fillStyle = color; g.fillText(s, x, y);
        return size;
      }
      function paw(x, y, s, color, rot) {
        g.save(); g.translate(x, y); g.rotate(rot || 0); g.scale(s, s); g.fillStyle = color;
        g.beginPath(); g.ellipse(0, 10, 20, 16, 0, 0, Math.PI * 2); g.fill();
        var toes = [[-23, -10, -0.5], [-9, -23, -0.15], [9, -23, 0.15], [23, -10, 0.5]];
        for (var i = 0; i < toes.length; i++) {
          g.beginPath(); g.ellipse(toes[i][0], toes[i][1], 8, 11, toes[i][2], 0, Math.PI * 2); g.fill();
        }
        g.restore();
      }
      function star(x, y, r, color) {
        g.save(); g.fillStyle = color; g.beginPath();
        g.moveTo(x, y - r);
        g.quadraticCurveTo(x + r * .18, y - r * .18, x + r, y);
        g.quadraticCurveTo(x + r * .18, y + r * .18, x, y + r);
        g.quadraticCurveTo(x - r * .18, y + r * .18, x - r, y);
        g.quadraticCurveTo(x - r * .18, y - r * .18, x, y - r);
        g.closePath(); g.fill(); g.restore();
      }
      var seed = 17;
      function rnd() { seed = (seed * 16807) % 2147483647; return (seed - 1) / 2147483646; }

      g.textAlign = 'center'; g.textBaseline = 'middle'; g.lineJoin = 'round';

      // 外层夜紫色背景
      var bg = g.createLinearGradient(0, 0, W, H);
      bg.addColorStop(0, '#4A315C'); bg.addColorStop(.55, '#352344'); bg.addColorStop(1, '#2B1B3D');
      g.fillStyle = bg; g.fillRect(0, 0, W, H);

      // 奶油色纸卡片
      var X = 36, Y = 32, CW = W - 72, CH = H - 64;
      g.save(); g.shadowColor = 'rgba(20,10,25,.38)'; g.shadowBlur = 24; g.shadowOffsetY = 10;
      rr(X, Y, CW, CH, 56); g.fillStyle = '#FFF8E9'; g.fill(); g.restore();

      g.save(); rr(X, Y, CW, CH, 56); g.clip();
      if (art.img.paper) {
        g.globalAlpha = .55;
        g.drawImage(art.img.paper, 30, 30, 196, 260, X, Y, CW, CH);
        g.globalAlpha = 1;
      }
      for (var n = 0; n < 14000; n++) {
        var px = X + rnd() * CW, py = Y + rnd() * CH;
        g.fillStyle = rnd() > .5 ? 'rgba(120,80,35,.045)' : 'rgba(255,255,255,.30)';
        g.fillRect(px, py, 2, 2);
      }

      // 顶部：App 图标 + 大号 App 名字
      var hg = g.createLinearGradient(0, Y, 0, 555);
      hg.addColorStop(0, '#4B315F'); hg.addColorStop(1, '#30203F');
      g.fillStyle = hg; g.fillRect(X, Y, CW, 523);
      var glow = g.createRadialGradient(W / 2, 190, 20, W / 2, 190, 430);
      glow.addColorStop(0, 'rgba(255,190,110,.32)'); glow.addColorStop(1, 'rgba(255,190,110,0)');
      g.fillStyle = glow; g.fillRect(X, Y, CW, 523);

      paw(170, 175, 1.65, 'rgba(255,224,150,.16)', -.35);
      paw(275, 235, .85, 'rgba(255,224,150,.22)', -.15);
      paw(910, 175, 1.65, 'rgba(255,224,150,.16)', .35);
      paw(805, 235, .85, 'rgba(255,224,150,.22)', .15);
      star(335, 125, 24, '#FFD54A'); star(750, 125, 19, '#FFD54A');
      star(255, 100, 10, '#FFE9A8'); star(835, 98, 11, '#FFE9A8');

      var IS = 224, ix = (W - IS) / 2, iy = 70;
      g.save(); g.shadowColor = 'rgba(15,5,20,.45)'; g.shadowBlur = 22; g.shadowOffsetY = 10;
      rr(ix - 7, iy - 7, IS + 14, IS + 14, 57); g.fillStyle = '#FFF3D2'; g.fill(); g.restore();
      g.save(); rr(ix, iy, IS, IS, 50); g.clip(); g.drawImage(art.img.icon, ix, iy, IS, IS); g.restore();

      g.save(); g.shadowColor = 'rgba(60,25,5,.65)'; g.shadowBlur = 0; g.shadowOffsetY = 6;
      text(store.name, W / 2, 365, 128, '#FFF4CF', 900, 900);
      g.restore();

      // 搜索提示
      setFont(39, 800);
      var searchSize = 39;
      while (g.measureText(store.search).width > 790 && searchSize > 24) { searchSize--; setFont(searchSize, 800); }
      var sw = Math.min(900, g.measureText(store.search).width + 124);
      rr((W - sw) / 2, 443, sw, 76, 38); g.fillStyle = '#FFE18A'; g.fill();
      g.lineWidth = 3; g.strokeStyle = '#D8A64D'; g.stroke();
      var startX = (W - sw) / 2 + 40;
      g.save(); g.strokeStyle = '#5A2A08'; g.lineWidth = 5; g.lineCap = 'round';
      g.beginPath(); g.arc(startX + 12, 478, 12, 0, Math.PI * 2); g.stroke();
      g.beginPath(); g.moveTo(startX + 21, 487); g.lineTo(startX + 32, 498); g.stroke(); g.restore();
      text(store.search, W / 2 + 22, 482, searchSize, '#4F2B0E', 800);

      g.fillStyle = '#C9964A'; g.fillRect(X, 551, CW, 7);

      // 底部淡淡的爪印装饰
      paw(125, 1120, 1.2, 'rgba(185,143,98,.13)', -.4);
      paw(960, 1080, 1.2, 'rgba(185,143,98,.13)', .4);

      // 邀请码
      g.save(); g.shadowColor = 'rgba(122,80,35,.15)'; g.shadowBlur = 14; g.shadowOffsetY = 6;
      rr(100, 598, 880, 300, 38); g.fillStyle = '#FFFDF5'; g.fill(); g.restore();
      g.save(); rr(116, 614, 848, 268, 28); g.setLineDash([18, 13]); g.lineWidth = 4; g.strokeStyle = '#D49A55'; g.stroke(); g.restore();
      var label = lang === 'ja' ? '招待コード' : (lang === 'en' ? 'Invite code' : '邀请码');
      text(label, W / 2, 660, 36, '#7A4A22', 800);
      paw(W / 2 - g.measureText(label).width / 2 - 42, 660, .55, '#C9823C', -.2);
      setFont(36, 800);
      paw(W / 2 + g.measureText(label).width / 2 + 42, 660, .55, '#C9823C', .2);
      text(String(code || ''), W / 2, 775, 142, '#A94712', 900, 790);

      // 邀请原文（不改字），均衡换行
      var maxW = 860, msgSize = 42, lines = [];
      var units = [], word = '';
      for (var i = 0; i < txt.length; i++) {
        // App 名字整体换行，不拆到两行
        var whole = null;
        var names = ['喵喵爱记账', 'にゃんこ家計簿に参加してね。', 'にゃんこ家計簿', '有料登録後、', '招待コード', '1か月', '2人とも', '1 个月'];
        for (var ni = 0; ni < names.length; ni++) if (txt.substr(i, names[ni].length) === names[ni]) whole = names[ni];
        if (whole) { if (word) units.push(word); word = ''; units.push(whole); i += whole.length - 1; continue; }
        var ch = txt.charAt(i);
        if (ch === ' ') { if (word) units.push(word); units.push(' '); word = ''; }
        else if (/[A-Za-z0-9.,!?'’\-]/.test(ch)) word += ch;
        else { if (word) units.push(word); word = ''; units.push(ch); }
      }
      if (word) units.push(word);
      function wrap(width) {
        var out = [], cur = '';
        for (var u = 0; u < units.length; u++) {
          var unit = units[u];
          if (unit === ' ' && !cur) continue;
          var t = cur + unit;
          var closing = /^[、。，．！？）」』,.!?]$/.test(unit) || (lang === 'ja' && /^[でにをはがもゃゅょっー]$/.test(unit));
          if (g.measureText(t).width > width && cur && !closing) {
            out.push(cur.replace(/ +$/, '')); cur = unit === ' ' ? '' : unit;
          } else cur = t;
        }
        if (cur) out.push(cur.replace(/ +$/, ''));
        return out;
      }
      do {
        setFont(msgSize, 700);
        lines = wrap(maxW);
        if (lines.length <= 3) break;
        msgSize -= 2;
      } while (msgSize > 28);
      if (lines.length > 1) {
        var lo = 300, hi = maxW, want = lines.length;
        while (hi - lo > 4) {
          var mid = (lo + hi) / 2;
          if (wrap(mid).length <= want) hi = mid; else lo = mid;
        }
        lines = wrap(hi);
      }
      var lh = msgSize + 18;
      // 小猫在左下，邀请文字在上方居中
      var msgTop = 958;
      for (var k = 0; k < lines.length; k++) text(lines[k], W / 2, msgTop + k * lh, msgSize, '#4F321C', 700);

      // 底部毛绒小猫和舞台
      var cat = art.img.cat;
      if (cat) {
        var msgBottom = msgTop + (lines.length - 1) * lh + msgSize / 2;
        var availTop = msgBottom + 40;
        var catH = Math.min(320, 1418 - availTop);
        var catW = catH * cat.naturalWidth / cat.naturalHeight;
        var baseY = 1410;
        g.fillStyle = '#F3DDB5';
        g.beginPath(); g.ellipse(W / 2, baseY - 8, catW * .85, 30, 0, 0, Math.PI * 2); g.fill();
        g.save(); g.shadowColor = 'rgba(90,50,20,.18)'; g.shadowBlur = 16; g.shadowOffsetY = 8;
        g.drawImage(cat, (W - catW) / 2, baseY - catH, catW, catH); g.restore();
        paw(245, baseY - 90, 1.5, 'rgba(190,130,65,.28)', -.4);
        paw(175, baseY - 175, 1.0, 'rgba(190,130,65,.22)', -.5);
        paw(835, baseY - 90, 1.5, 'rgba(190,130,65,.28)', .4);
        paw(905, baseY - 175, 1.0, 'rgba(190,130,65,.22)', .5);
        star(335, baseY - 190, 22, '#E8AE45'); star(750, baseY - 175, 18, '#E8AE45');
      }

      // 卡片内侧缝线
      g.restore();
      rr(X, Y, CW, CH, 56); g.lineWidth = 9; g.strokeStyle = '#C9964A'; g.stroke();
      rr(X + 16, Y + 16, CW - 32, CH - 32, 42);
      g.save(); g.setLineDash([12, 12]); g.lineWidth = 2.5; g.strokeStyle = 'rgba(185,143,98,.45)'; g.stroke(); g.restore();

      var url = c.toDataURL('image/png');
      var b64 = url.split(',')[1] || '';
      var bin = atob(b64), arr = new Uint8Array(bin.length);
      for (var j = 0; j < bin.length; j++) arr[j] = bin.charCodeAt(j);
      return new File([arr], 'invite.png', { type: 'image/png' });
    } catch (e) { return null; }
  }
  function sendInviteCard(txt, code) {
    var f = inviteCardFile(txt, code);
    try {
      if (f && navigator.canShare && navigator.canShare({ files: [f] })) {
        navigator.share({ files: [f] }).catch(function () {});
        return;
      }
    } catch (e) {}
    navigator.share({ text: txt }).catch(function () {});
  }
  function shareInvite(txt, code) {
    var art = loadInviteArt();
    if (art.done) { sendInviteCard(txt, code); return; }
    art.promise.then(function () { sendInviteCard(txt, code); });
  }
  function loadInvite() {
    if (!invPaid()) { invSrv = null; renderInvite(); return; }
    if (!(global_cfg() && global_cfg().base)) { invSrv = null; renderInvite(); return; }
    invSrv = 'loading'; renderInvite();
    invClient.status().then(function (s) { invSrv = (s && s.unlocked) ? s : 'unavailable'; renderInvite(); }, function () { invSrv = 'unavailable'; renderInvite(); });
  }
  $('invite-box').addEventListener('click', function (ev) {
    var id = ev.target && ev.target.id;
    if (!invPaid() || !invSrv || invSrv === 'loading' || invSrv === 'unavailable') return;
    if (id === 'inv-copy' || id === 'inv-share') {
      var code = invSrv.code, txt = T('inv_share_text', { code: code });
      if (id === 'inv-share' && navigator.share) { shareInvite(txt, code); return; }
      var done = function () { invMsg(''); var e = $('inv-msg'); if (e) { e.style.color = ''; e.textContent = T('inv_copied'); } };
      if (navigator.clipboard && navigator.clipboard.writeText) navigator.clipboard.writeText(id === 'inv-share' ? txt : code).then(done, done); else done();
    } else if (id === 'inv-enter') {
      var v = ($('inv-input').value || '').trim();
      if (!v) { invMsg('inv_err_invalid'); return; }
      $('inv-enter').disabled = true;
      invClient.enter(v).then(function (r) {
        if (r && r.ok) { invClient.status().then(function (s) { invSrv = s && s.unlocked ? s : invSrv; renderInvite(); invMsg(''); var e = $('inv-msg'); if (e) { e.style.color = '#2E7D32'; e.textContent = T('inv_enter_ok'); } }); }
        else { renderInvite(); invMsg(LedgerInvite.ERR[r && r.error] || 'inv_err_net'); }
      }, function () { renderInvite(); invMsg('inv_err_net'); });
    } else if (id === 'inv-claim') {
      claimInviteMonth();
    }
  });
  function claimInviteMonth() {   // 领取下个月免费：服务器签名 → 苹果确认窗口。未开通（purchaseEnabled=false）时按钮是灰的，走不到这里
    var c = global_cfg() || {};
    if (!c.purchaseEnabled || !LN || !LN.storePurchaseOffer) { invMsg('inv_claim_soon'); return; }
    $('inv-claim').disabled = true;
    invClient.claim().then(function (r) {
      if (!r || !r.ok || !r.offer) { renderInvite(); invMsg('inv_err_net'); return; }
      return LN.storePurchaseOffer({ id: PRODUCT_ID, offerID: r.offer.offerID, keyID: r.offer.keyID, nonce: r.offer.nonce, timestamp: r.offer.timestamp, signature: r.offer.signature }).then(function (p) {
        loadInvite();
        if (p && p.status === 'cancelled') invMsg('pw_cancelled');
      });
    }).then(null, function () { renderInvite(); invMsg('inv_err_net'); });
  }
  function openSettings() {
    psMsg(''); paintLangUI(); $('pw-settings-mask').hidden = false; loadInvite();
    clearInterval(invTimer); invTimer = setInterval(function () { if ($('pw-settings-mask').hidden) clearInterval(invTimer); else if (invSrv && invSrv.canEnterCode && $('inv-window')) { var r = LedgerInvite.remaining(invSrv.enterCodeWindowEndsAt, Date.now()); if (r.done) loadInvite(); else $('inv-window').textContent = T('inv_window_left', { h: r.h, m: r.m }); } }, 60000);
  }
  function closeSettings() { $('pw-settings-mask').hidden = true; clearInterval(invTimer); }
  $('trial-badge').addEventListener('click', openPaywall);
  $('pw-later').addEventListener('click', closePaywall);
  $('pw-thanks-btn').addEventListener('click', closePaywall);
  $('tab-settings').addEventListener('click', openSettings);   // 底部页签栏的「设置」：任何订阅状态、任何页签都在
  $('ps-close').addEventListener('click', closeSettings);
  $('pw-settings-mask').addEventListener('click', function (ev) { if (ev.target === $('pw-settings-mask')) closeSettings(); });
  $('pw-manage').addEventListener('click', function () {
    if (!LN) { psMsg('pw_no_native'); return; }
    LN.storeManage().then(function () {}, function () { psMsg('pw_err'); });
  });
  $('pw-buy').addEventListener('click', function () {
    if (pwBusy) return;
    if (!LN) { pwMsg('pw_no_native'); return; }
    if (!pwProduct) { pwPriceFailed = false; loadPrice(); return; }
    pwBusy = true; pwMsg(''); renderPaywall();
    LN.storePurchase({ id: PRODUCT_ID }).then(function (r) {
      if (r && r.status === 'success' && r.entitled) { onSubscribed(r); return; }
      pwBusy = false;
      pwMsg(r && r.status === 'cancelled' ? 'pw_cancelled' : (r && r.status === 'pending' ? 'pw_pending' : 'pw_err'));
      renderPaywall();
    }, function () { pwBusy = false; pwMsg('pw_err'); renderPaywall(); });
  });
  $('pw-restore').addEventListener('click', function () {
    if (pwBusy) return;
    if (!LN) { psMsg('pw_no_native'); return; }
    pwBusy = true; psMsg(''); renderPaywall();
    LN.storeRestore({ id: PRODUCT_ID }).then(function (r) {
      if (r && r.entitled) { closeSettings(); onSubscribed(r); return; }
      pwBusy = false; psMsg('pw_restore_none'); renderPaywall();
    }, function () { pwBusy = false; psMsg('pw_restore_err'); renderPaywall(); });
  });
  if (LN && LN.addListener) {   // 在别处发生的交易：续订、退款、家长批准、其它设备
    try {
      LN.addListener('entitlementChanged', function (info) {
        access.apply(info).then(refreshTrialUI);
      });
    } catch (e) {}
  }
  // 新增账目的总闸：没有有效订阅（含免费试用）→ 弹付费墙，返回 false
  function gate() {
    if (access.canAdd()) return true;
    refreshTrialUI();
    openPaywall();
    return false;
  }
  // 隐藏调试开关：在「选择语言」里连点版本号 7 次，切换「模拟订阅已结束（强制上锁）」。默认关；只能锁，不能解锁。
  var verTaps = 0, verTimer = null;
  $('ver-line').addEventListener('click', function () {
    verTaps++; clearTimeout(verTimer);
    verTimer = setTimeout(function () { verTaps = 0; }, 3000);
    if (verTaps >= 7) {
      verTaps = 0;
      var on = !access.status().debug;
      access.setDebugExpire(on);
      refreshTrialUI();
      toast(T(on ? 'dbg_on' : 'dbg_off'));
    }
  });
  function paintVersion() { $('ver-line').textContent = T('ver_line', { v: APP_VERSION }); }
  setInterval(refreshTrialUI, 30000);
  document.addEventListener('visibilitychange', function () { if (!document.hidden) { access.sync().then(refreshTrialUI); refreshTrialUI(); } });

  // ---------- 记账 ----------
  function describe(e) {
    var when = e.date === todayISO() ? T('today') : dateLabel(e.date);
    return T('describe', { what: e.note || cn(e.category), amt: money(e.amount), when: when });
  }
  function addExpense(fields) {
    if (!gate()) return null;    // 最后一道闸：任何新增路径都必须过这里
    var ym = (fields.date || todayISO()).slice(0, 7);
    var cat = fields.category;
    var beforeTotal = monthSum(ym);
    var beforeCat = monthSum(ym, cat);
    var e = {
      id: uid(),
      amount: fields.amount, category: fields.category, note: fields.note || '',
      payment: '', date: fields.date, raw: fields.raw || '',
      createdAt: Date.now()
    };
    if (fields.photos && fields.photos.length) e.photos = fields.photos.slice(); // [receipt]
    expenses.push(e); save();
    viewDate = e.date;
    renderAll();
    toast(describe(e), e.id, hasPhoto(e) ? null : e.id); // [receipt]
    checkBudgetAfterChange(ym, cat, beforeTotal, beforeCat);
    voiceAfterAdd(e, ym, beforeTotal);   // 搞怪互动语音（一次只播一句）
    if (review) review.afterAdd();   // 好评弹窗：只在新记成功后、界面稳定后、第 2/4/6 天（见 review.js）
    return e;
  }
  // 记账后搞怪语音，优先级：超额度 > 快到额度 > 大额 > 深夜/连续夸奖/省钱夸奖 > 普通成功
  function voiceAfterAdd(e, ym, beforeTotal) {
    if (!window.VoicePack) return;
    var scene = 'ledger_ok';
    var quota = budgets.monthly;
    var afterTotal = monthSum(ym);
    if (quota > 0 && afterTotal > quota) scene = 'budget_over';
    else if (quota > 0 && beforeTotal < quota * 0.8 && afterTotal >= quota * 0.8) scene = 'budget_warn';
    else if (e.amount >= 10000) scene = 'ledger_big';
    else if (new Date().getHours() >= 23) scene = 'late_night';
    else {
      var todayCount = expenses.filter(function (x) { return x.date === todayISO(); }).length;
      var now = new Date();
      if (todayCount >= 5 && todayCount % 5 === 0) scene = 'streak';
      else if (quota > 0 && ym === todayISO().slice(0, 7) && now.getDate() >= 20 && afterTotal < quota * 0.5) {
        // 月底还剩一半以上额度：一天只夸一次
        var key = 'voiceLedger.frugal.' + todayISO();
        try {
          if (!localStorage.getItem(key)) { localStorage.setItem(key, '1'); scene = 'budget_frugal'; }
        } catch (err) {}
      }
    }
    VoicePack.play(scene);
  }
  function submitText(text) {
    /* 意图分流（纯函数在 parser.js，测试共用）：ledger 直接记账；
     * memo/ask 弹补填弹窗，memo 高亮「记成备忘」。时间数字不算金额，
     * 「明天15:00去银行」不会再记成 ¥15；「明天交房租50000」有金额不拦。 */
    var c = P.classifyVoiceIntent(text, todayISO());
    if (c.type !== 'ledger') { openFill(c.expense); return; }
    addExpense(c.expense);
  }

  // ---------- 每日视图 ----------
  function renderDay() {
    var isToday = viewDate === todayISO();
    $('day-title').textContent = dateLabel(viewDate) + (isToday ? T('today_suffix') : '');
    $('back-today-row').hidden = isToday;
    $('day-picker').value = viewDate;
    var list = byDate(viewDate).slice().sort(function (a, b) { return a.createdAt - b.createdAt; });
    var total = sum(list);
    $('day-count').textContent = T('day_count', { n: list.length });
    $('day-total').textContent = money(total);
    var box = $('day-list');
    box.innerHTML = '';
    if (!list.length) { box.innerHTML = '<div class="empty-tip">' + esc(T('empty_day')) + '</div>'; renderBudgetDay(); return; }
    list.forEach(function (e) {
      var div = document.createElement('div');
      div.className = 'entry' + (hasPhoto(e) ? ' has-photo' : '');
      var sub = '';
      var entryDay = new Intl.DateTimeFormat('zh-CN', { timeZone: 'Asia/Tokyo', year: 'numeric', month: 'numeric', day: 'numeric' }).format(new Date(e.createdAt));
      var viewDay = new Intl.DateTimeFormat('zh-CN', { timeZone: 'Asia/Tokyo', year: 'numeric', month: 'numeric', day: 'numeric' }).format(parseISO(e.date));
      if (entryDay !== viewDay) sub = T('added_at', { time: fullTimeLabel(e.createdAt) });
      div.innerHTML = '<div class="entry-time"></div><div class="entry-main"><div class="entry-note"></div><div class="entry-sub"></div></div>' + (hasPhoto(e) ? photoBadgeHTML(e) : '') + '<div class="entry-amount"></div>';
      div.querySelector('.entry-time').textContent = timeLabel(e.createdAt);
      div.querySelector('.entry-note').textContent = e.note || cn(e.category);
      div.querySelector('.entry-sub').innerHTML = '<span class="cat-tag">' + catDot(e.category) + esc(cn(e.category)) + '</span>' + (sub ? ' · ' + esc(sub) : '');
      div.querySelector('.entry-amount').textContent = money(e.amount);
      div.addEventListener('click', function () { openEdit(e.id); });
      box.appendChild(div);
    });
    renderBudgetDay();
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
  function categoryHTML(list) {
    var map = {};
    list.forEach(function (e) { map[e.category] = (map[e.category] || 0) + (+e.amount || 0); });
    var rows = Object.keys(map).sort(function (a, b) { return map[b] - map[a]; })
      .map(function (c) { return '<div class="cat-row"><span class="cat-tag">' + catDot(c) + esc(cn(c)) + '</span><span class="amt">' + money(map[c]) + '</span></div>'; }).join('');
    return '<div class="stat-card"><div class="section-title">' + T('by_category') + '</div>' + (rows || '<div class="empty-tip">' + T('none_yet') + '</div>') + '</div>';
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
      var lbl = weekdayName(parseISO(d.iso));
      var aria = T('view_day_aria', { label: dateLabel(d.iso) });
      return '<button type="button" class="bar-col tappable" data-jump-day="' + d.iso + '" aria-label="' + aria + '"><div class="bar-value">' + (d.sum ? Math.round(d.sum) : '') + '</div><div class="bar" style="height:' + h + 'px"></div><div class="bar-label">' + esc(lbl) + '</div></button>';
    }).join('');
    var dayRows = days.filter(function (d) { return d.sum > 0; }).map(function (d) {
      var aria = T('view_day_aria', { label: dateLabel(d.iso) });
      return '<button type="button" class="month-row tappable" data-jump-day="' + d.iso + '" aria-label="' + aria + '"><span>' + dateLabel(d.iso) + '</span><span class="amt">' + money(d.sum) + '</span></button>';
    }).join('');
    $('week-body').innerHTML =
      '<div class="stat-card"><div class="stat-sub">' + T('week_total') + '</div><div class="stat-total">' + money(total) + '</div>' +
      '<div class="bars">' + bars + '</div></div>' +
      (dayRows ? '<div class="stat-card"><div class="section-title">' + T('by_day') + '</div>' + dayRows + '</div>' : '') +
      categoryHTML(list) + rangeListHTML('week', list);
  }
  $('week-prev').addEventListener('click', function () { weekAnchor = addDays(weekAnchor, -7); renderWeek(); });
  $('week-next').addEventListener('click', function () { weekAnchor = addDays(weekAnchor, 7); renderWeek(); });

  function renderMonth() {
    var y = +monthAnchor.slice(0, 4), m = +monthAnchor.slice(5, 7);
    $('month-title').textContent = T('month_title', { y: y, m: m });
    var from = fmt(new Date(y, m - 1, 1)), to = fmt(new Date(y, m, 0));
    var list = inRange(from, to);
    var total = sum(list);
    var daysInMonth = new Date(y, m, 0).getDate();
    var elapsed = (monthAnchor === todayISO().slice(0, 7)) ? +todayISO().slice(8, 10) : daysInMonth;
    var avg = elapsed > 0 ? Math.round(total / elapsed) : 0;
    $('month-body').innerHTML =
      '<div class="stat-card"><div class="stat-sub">' + T('month_total') + '</div><div class="stat-total">' + money(total) + '</div>' +
      '<div class="stat-sub">' + T('month_avg', { avg: money(avg), n: list.length }) + '</div></div>' +
      categoryHTML(list) + rangeListHTML('month', list);
    renderBudgetMonth();
  }
  function shiftMonth(delta) {
    var y = +monthAnchor.slice(0, 4), m = +monthAnchor.slice(5, 7) + delta;
    while (m < 1) { m += 12; y -= 1; } while (m > 12) { m -= 12; y += 1; }
    monthAnchor = y + '-' + pad(m);
  }
  $('month-prev').addEventListener('click', function () { shiftMonth(-1); renderMonth(); });
  $('month-next').addEventListener('click', function () { shiftMonth(1); renderMonth(); });

  function renderYear() {
    $('year-title').textContent = T('year_title', { y: yearAnchor });
    var list = inRange(yearAnchor + '-01-01', yearAnchor + '-12-31');
    var total = sum(list);
    var rows = '', monthsWithData = 0, i, mm, ml, ms;
    for (i = 1; i <= 12; i++) {
      mm = yearAnchor + '-' + pad(i);
      ml = list.filter(function (e) { return e.date.slice(0, 7) === mm; });
      ms = sum(ml);
      if (ms > 0) monthsWithData++;
      rows += '<button type="button" class="month-row tappable" data-jump-month="' + mm + '" aria-label="' + esc(T('view_month_aria', { m: i, mon: I.list('months_short')[i - 1] })) + '"><span>' + esc(T('month_row', { m: i, mon: I.list('months_short')[i - 1] })) + '</span><span class="amt">' + (ms ? money(ms) : '—') + '</span></button>';
    }
    var avg = monthsWithData > 0 ? Math.round(total / monthsWithData) : 0;
    $('year-body').innerHTML =
      '<div class="stat-card"><div class="stat-sub">' + T('year_total') + '</div><div class="stat-total">' + money(total) + '</div>' +
      '<div class="stat-sub">' + T('year_avg', { avg: money(avg), n: list.length }) + '</div></div>' +
      '<div class="stat-card"><div class="section-title">' + T('by_month') + '</div>' + rows + '</div>' +
      categoryHTML(list);
  }
  $('year-prev').addEventListener('click', function () { yearAnchor -= 1; renderYear(); });
  $('year-next').addEventListener('click', function () { yearAnchor += 1; renderYear(); });

  // ---------- 页签 ----------
  function showTab(tab) {
    document.querySelectorAll('.tabbar button[data-tab]').forEach(function (b) {
      b.classList.toggle('on', b.dataset.tab === tab);
    });
    ['day', 'memo', 'week', 'month', 'year'].forEach(function (t) { $('view-' + t).hidden = t !== tab; });
    renderAll();
  }
  function openDay(iso) {
    if (!iso) return;
    viewDate = iso;
    showTab('day');
  }
  function openMonth(ym) {
    if (!ym) return;
    monthAnchor = ym;
    showTab('month');
  }
  function bindJump(container) {
    if (!container || container._jumpBound) return;
    container._jumpBound = true;
    container.addEventListener('click', function (ev) {
      var dayEl = ev.target.closest('[data-jump-day]');
      if (dayEl && container.contains(dayEl)) { openDay(dayEl.getAttribute('data-jump-day')); return; }
      var monthEl = ev.target.closest('[data-jump-month]');
      if (monthEl && container.contains(monthEl)) openMonth(monthEl.getAttribute('data-jump-month'));
    });
    function markPressed(ev) {
      var el = ev.target.closest && ev.target.closest('.tappable');
      if (el && container.contains(el)) el.classList.add('is-pressed');
    }
    function clearPressed() {
      var list = container.querySelectorAll('.is-pressed');
      for (var i = 0; i < list.length; i++) list[i].classList.remove('is-pressed');
    }
    container.addEventListener('pointerdown', markPressed);
    container.addEventListener('pointerup', clearPressed);
    container.addEventListener('pointercancel', clearPressed);
    container.addEventListener('pointerleave', clearPressed);
    container.addEventListener('touchstart', markPressed, { passive: true });
    container.addEventListener('touchend', clearPressed);
    container.addEventListener('touchcancel', clearPressed);
  }
  document.querySelectorAll('.tabbar button[data-tab]').forEach(function (btn) {
    btn.addEventListener('click', function () { showTab(btn.dataset.tab); });
  });
  bindJump($('week-body'));
  bindJump($('month-body'));
  bindJump($('year-body'));
  bindRangeList($('week-body'));
  bindRangeList($('month-body'));

  function renderAll() { renderDay(); if (window.LedgerMemo) window.LedgerMemo.render(); renderWeek(); renderMonth(); renderYear(); }

  // ---------- 打字记账 / 手动记账 ----------
  function doType() {
    if (!gate()) return;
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
      var o = document.createElement('option'); o.value = c; o.textContent = cn(c);
      if (c === val) o.selected = true;
      sel.appendChild(o);
    });
  }
  $('manual-toggle').addEventListener('click', function () {
    var f = $('manual-form');
    if (f.hidden && !gate()) return;
    f.hidden = !f.hidden;
    if (!f.hidden) { $('m-date').value = viewDate; fillCategorySelect($('m-category'), 'other'); }
    manualPhoto.clear(); // [receipt]
  });
  $('manual-form').addEventListener('submit', function (ev) {
    ev.preventDefault();
    if (!gate()) return;
    var form = this;
    var amt = parseFloat($('m-amount').value);
    if (!(amt > 0)) return;
    var fields = {
      amount: amt, note: $('m-note').value.trim(), category: $('m-category').value,
      date: $('m-date').value || todayISO(), raw: ''
    };
    form.reset(); form.hidden = true;
    manualPhoto.commit().then(function (ids) { fields.photos = ids; addExpense(fields); manualPhoto.clear(); });
  });

  // ---------- 编辑 ----------
  function openEdit(id) {
    var e = expenses.find(function (x) { return x.id === id; });
    if (!e) return;
    editingId = id;
    $('e-amount').value = e.amount;
    $('e-note').value = e.note || '';
    fillCategorySelect($('e-category'), e.category);
    $('e-date').value = e.date;
    $('e-raw').textContent = (e.raw ? T('edit_raw_with', { raw: e.raw, time: fullTimeLabel(e.createdAt) }) : T('added_at', { time: fullTimeLabel(e.createdAt) }));
    editPhoto.setIds(e.photos || []); // [receipt]
    $('edit-mask').hidden = false;
  }
  $('e-cancel').addEventListener('click', function () { $('edit-mask').hidden = true; editPhoto.clear(); });
  $('e-delete').addEventListener('click', function () {
    var gone = expenses.filter(function (x) { return x.id === editingId; });
    expenses = expenses.filter(function (x) { return x.id !== editingId; });
    gone.forEach(dropEntryPhotos); // [receipt] 删账就删照片
    save(); $('edit-mask').hidden = true; editPhoto.clear(); renderAll(); toast(T('deleted'));
    if (window.VoicePack) VoicePack.play('delete');
  });
  $('edit-form').addEventListener('submit', function (ev) {
    ev.preventDefault();
    var e = expenses.find(function (x) { return x.id === editingId; });
    if (!e) return;
    var amt = parseFloat($('e-amount').value);
    if (!(amt > 0)) return;
    var newDate = $('e-date').value || e.date;
    var newCat = $('e-category').value;
    var ym = newDate.slice(0, 7);
    var beforeTotal = monthSum(ym);
    var beforeCat = monthSum(ym, newCat);
    e.amount = amt; e.note = $('e-note').value.trim(); e.category = newCat;
    e.date = newDate;
    editPhoto.commit().then(function (ids) { // [receipt]
      if (ids.length) e.photos = ids; else delete e.photos;
      save(); $('edit-mask').hidden = true; editPhoto.clear(); viewDate = e.date; renderAll(); toast(T('edited'));
      checkBudgetAfterChange(ym, newCat, beforeTotal, beforeCat);
    });
  });

  // ---------- 没听出金额时补填 ----------
  function openFill(r) {
    fillParsed = r;
    $('f-raw').textContent = r.raw ? T('fill_said', { raw: r.raw }) : '';
    var memoLike = P.classifyVoiceIntent(r.raw || '', todayISO()).type === 'memo';
    $('f-memo-hint').hidden = !memoLike;
    $('f-memo-hint').textContent = memoLike ? T('fill_memo_hint') : '';
    $('f-as-memo').classList.toggle('hot', memoLike);
    $('f-amount').value = '';
    $('f-note').value = r.note || '';
    fillCategorySelect($('f-category'), r.category);
    $('f-date').value = r.date;
    fillPhoto.clear(); // [receipt]
    $('fill-mask').hidden = false;
    setTimeout(function () { $('f-amount').focus(); }, 50);
  }
  $('f-cancel').addEventListener('click', function () { $('fill-mask').hidden = true; fillPhoto.clear(); });
  $('f-as-memo').addEventListener('click', function () {
    var raw = fillParsed && fillParsed.raw ? fillParsed.raw : $('f-note').value.trim();
    if (!raw || !window.LedgerMemo || !LedgerMemo.addFromText) return;
    LedgerMemo.addFromText(raw);   // 解析日期/时间/清单、排提醒、播添加备忘语音
    $('fill-mask').hidden = true; fillPhoto.clear();
    showTab('memo');
    toast(T('fill_memo_saved'));
  });
  $('fill-form').addEventListener('submit', function (ev) {
    ev.preventDefault();
    var amt = parseFloat($('f-amount').value);
    if (!(amt > 0)) return;
    var fields = {
      amount: amt, note: $('f-note').value.trim(), category: $('f-category').value,
      date: $('f-date').value || todayISO(), raw: fillParsed ? fillParsed.raw : ''
    };
    $('fill-mask').hidden = true;
    fillPhoto.commit().then(function (ids) { fields.photos = ids; addExpense(fields); fillPhoto.clear(); });
  });

  // ---------- 拍小票记账：拍/选一张小票 → 本机 OCR（Apple Vision，离线免费）→ 确认表 → 记账 ----------
  var scanDraft = null; // { data, parsed }
  function ocrNative() {
    var C = window.Capacitor;
    try {
      if (C && C.Plugins && C.Plugins.VisionOcr && (!C.isNativePlatform || C.isNativePlatform())) return C.Plugins.VisionOcr;
    } catch (err) {}
    return null;
  }
  // 返回识别出的文字；null = 这台设备/环境没有 OCR（浏览器、没同步原生插件）
  function ocrRecognize(dataUrl) {
    if (typeof window.__OCR_MOCK === 'function') {
      return Promise.resolve().then(function () { return window.__OCR_MOCK(dataUrl); }).then(function (t) { return t == null ? null : String(t); });
    }
    var pl = ocrNative();
    if (!pl) return Promise.resolve(null);
    var work = pl.recognize({ image: String(dataUrl).replace(/^data:[^,]*,/, ''), languages: I.ocrLanguages }).then(function (r) { return (r && r.text) || ''; });
    var timeout = new Promise(function (resolve) { setTimeout(function () { resolve(null); }, 25000); });
    return Promise.race([work, timeout]).catch(function () { return null; });
  }
  function setScanBusy(on) { $('scan-busy').hidden = !on; }
  function scanDot() {
    var d = $('s-cat-dot');
    d.style.background = catColor($('s-category').value);
    d.setAttribute('data-category', $('s-category').value);
  }
  function openScanSheet(data, parsed, ocrText) {
    scanDraft = { data: data, parsed: parsed };
    $('scan-img').src = data;
    var amt = parsed && parsed.amount > 0 ? parsed.amount : null;
    $('s-amount').value = amt != null ? amt : '';
    fillCategorySelect($('s-category'), (parsed && parsed.category) || 'shopping');
    scanDot();
    $('s-note').value = (parsed && parsed.note) || '';
    $('s-date').value = (parsed && parsed.date) || todayISO();
    var st = $('scan-state');
    if (amt != null) { st.textContent = T('scan_state_ok', { amt: money(amt) }); st.setAttribute('data-state', 'ok'); }
    else if (ocrText === null) { st.textContent = T('scan_state_noocr'); st.setAttribute('data-state', 'none'); }
    else { st.textContent = T('scan_state_noamt'); st.setAttribute('data-state', 'none'); }
    $('scan-mask').hidden = false;
    if (amt == null) setTimeout(function () { try { $('s-amount').focus(); } catch (err) {} }, 60);
  }
  function processScanPhoto(dataUrl) {
    setScanBusy(true);
    var stored = null, ocrText = null;
    return Promise.all([
      compressImage(dataUrl).then(function (d) { stored = d; }),
      ocrRecognize(dataUrl).then(function (t) { ocrText = t; }, function () { ocrText = null; })
    ]).then(function () {
      var parsed = null;
      if (ocrText && window.ReceiptParser) { try { parsed = window.ReceiptParser.parseReceipt(ocrText, todayISO()); } catch (err) { parsed = null; } }
      setScanBusy(false);
      openScanSheet(stored, parsed, ocrText);
    }).catch(function () {
      setScanBusy(false);
      toast(T('photo_read_fail'));
    });
  }
  var scanBusyNow = false;
  function startScan() {
    if (scanBusyNow) return;
    if (!gate()) return;
    var cam = nativeCamera();
    if (cam) {
      scanBusyNow = true;
      cam.getPhoto({
        quality: 90, resultType: 'dataUrl', source: 'PROMPT',
        width: 2400, height: 2400, correctOrientation: true, saveToGallery: false, allowEditing: false,
        promptLabelHeader: T('scan_prompt_header'), promptLabelPhoto: T('cam_prompt_photo'), promptLabelPicture: T('cam_prompt_picture'), promptLabelCancel: T('cancel')
      }).then(function (r) { return processScanPhoto(r.dataUrl); }, function (err) {
        var m = String(err && err.message || err || '');
        if (/cancel/i.test(m)) return;
        if (/denied|permission|authori/i.test(m)) toast(T('photo_perm'));
        else toast(T('photo_read_fail'));
      }).then(function () { scanBusyNow = false; });
    } else {
      $('scan-file-input').value = '';
      $('scan-file-input').click();
    }
  }
  $('scan-btn').addEventListener('click', startScan);
  $('scan-file-input').addEventListener('change', function () {
    var f = this.files && this.files[0];
    if (!f) return;
    var url = URL.createObjectURL(f);
    setScanBusy(true);
    compressImage(url, 2400, 0.9).then(function (d) { URL.revokeObjectURL(url); return processScanPhoto(d); }, function () {
      URL.revokeObjectURL(url); setScanBusy(false); toast(T('photo_read_fail'));
    });
  });
  $('s-category').addEventListener('change', scanDot);
  $('s-cancel').addEventListener('click', function () { $('scan-mask').hidden = true; scanDraft = null; });
  $('scan-form').addEventListener('submit', function (ev) {
    ev.preventDefault();
    var amt = parseFloat($('s-amount').value);
    if (!(amt > 0) || !scanDraft) return;
    var fields = {
      amount: amt, note: $('s-note').value.trim(), category: $('s-category').value,
      date: $('s-date').value || todayISO(), raw: T('scan_prompt_header')
    };
    var data = scanDraft.data, id = newPhotoId();
    $('scan-mask').hidden = true; scanDraft = null;
    photoPut(id, data).then(function () { fields.photos = [id]; addExpense(fields); });
  });

  // ---------- 按住说话 ----------
  var SR = (window.Capacitor && window.Capacitor.Plugins && window.Capacitor.Plugins.SpeechRecognition) || null;
  var WebSR = window.SpeechRecognition || window.webkitSpeechRecognition || null;
  var holding = false, banked = '', sessionText = '', srActive = false, srStarting = false, webRec = null, permAsked = false;

  function liveText() {
    var t = (banked + (banked && sessionText ? ' ' : '') + sessionText).trim();
    $('mic-live').textContent = t ? '「' + t + '」' : '';
    return t;
  }
  function setStatus(s) { $('mic-status').textContent = s || ''; }

  // 原生插件路径
  function nativeStart() {
    if (!SR || !holding || srStarting || srActive) return;   // 防重复 start（原生插件重复启动会闪退）
    srStarting = true;
    SR.start({ language: I.speechLocale, partialResults: true, maxResults: 2, popup: false })
      .then(function () { srStarting = false; srActive = true; })
      .catch(function () { srStarting = false; srActive = false; });   // 有原生插件时绝不回退 WebSR 双开识别器
  }
  function nativeBegin() {
    function go() { nativeStart(); }
    if (!permAsked) {
      permAsked = true;
      SR.checkPermissions().then(function (st) {
        if (st && st.speechRecognition === 'granted') go();
        else SR.requestPermissions().then(function (r) {
          if (r && r.speechRecognition === 'granted') go(); else { holding = false; setStatus(T('mic_denied')); }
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
          setTimeout(nativeStart, 300);   // 引擎自断后等音频会话释放再续听
        }
      } else srActive = true;
    });
  }

  // 浏览器 Web Speech 路径（兜底，主要供电脑调试）
  function webStart() {
    if (!WebSR || !holding) return;
    try {
      webRec = new WebSR();
      webRec.lang = I.speechLocale;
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
        if (ev.error === 'not-allowed' || ev.error === 'audio-capture') { holding = false; setStatus(T('mic_denied')); }
      };
      webRec.start();
    } catch (e) {}
  }

  function pressStart(ev) {
    ev.preventDefault();
    if (holding) return;
    if (!gate()) return;
    holding = true; banked = ''; sessionText = '';
    if (window.VoicePack) VoicePack.setRecording(true);   // 停播互动语音，避免与录音抢音频会话
    $('mic-btn').classList.add('recording');
    $('mic-hint').textContent = T('mic_listening');
    setStatus(''); $('mic-live').textContent = '';
    if (SR) nativeBegin(); else webStart();
    if (!SR && !WebSR) { holding = false; setStatus(T('mic_unavailable')); }
  }
  function pressEnd(ev) {
    if (ev) ev.preventDefault();
    if (!holding) return;
    holding = false;
    $('mic-btn').classList.remove('recording');
    $('mic-hint').textContent = T('mic_hold');
    var finish = function () {
      if (window.VoicePack) VoicePack.setRecording(false);
      var t = (banked + ' ' + sessionText).trim();
      banked = ''; sessionText = ''; $('mic-live').textContent = '';
      if (t) submitText(t); else setStatus(T('mic_nothing'));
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

  // ---------- 预算界面 ----------
  function fillBar(el, spent, budget) {
    var level = budgetLevel(spent, budget);
    el.style.width = Math.min(100, budgetPct(spent, budget)) + '%';
    el.className = 'budget-bar-fill';
    el.setAttribute('data-budget-level', level);
    return level;
  }
  function budgetTail(left) { return left >= 0 ? T('b_tail_left', { amt: money(left) }) : T('b_tail_over', { amt: money(-left) }); }
  function budgetText(spent, budget) {
    return T('b_text', { spent: money(spent), budget: money(budget), tail: budgetTail(budget - spent) });
  }
  function spentByCategory(ym) {
    var map = {};
    CATEGORIES.forEach(function (c) { map[c] = monthSum(ym, c); });
    return map;
  }
  function paintSegments(fillEl, ym, totalSpent, budget) {
    var level = fillBar(fillEl, totalSpent, budget);
    fillEl.innerHTML = '';
    if (totalSpent > 0) {
      CATEGORIES.forEach(function (c) {
        var amt = monthSum(ym, c);
        if (amt <= 0) return;
        var seg = document.createElement('span');
        seg.className = 'budget-seg';
        seg.setAttribute('data-category', c);
        seg.style.width = (amt / totalSpent * 100) + '%';
        seg.style.background = catColor(c);
        fillEl.appendChild(seg);
      });
    }
    var bar = fillEl.parentNode;
    if (bar && bar.classList && bar.classList.contains('budget-bar')) {
      bar.setAttribute('data-budget-level', level);
      var tail = bar.querySelector('.budget-bar-over-tail');
      if (tail) tail.hidden = level !== 'over';
    }
    return level;
  }
  function segmentsHTML(ym, totalSpent) {
    if (!(totalSpent > 0)) return '';
    return CATEGORIES.map(function (c) {
      var amt = monthSum(ym, c);
      if (amt <= 0) return '';
      return '<span class="budget-seg" data-category="' + c + '" style="width:' + (amt / totalSpent * 100) + '%;background:' + catColor(c) + '"></span>';
    }).join('');
  }
  function paintLegend(el, ym) {
    if (!el) return;
    var items = CATEGORIES.map(function (c) { return { c: c, s: monthSum(ym, c) }; })
      .filter(function (x) { return x.s > 0; })
      .sort(function (a, b) { return b.s - a.s; });
    if (!items.length) { el.hidden = true; el.innerHTML = ''; return; }
    var top = items.slice(0, 4);
    el.hidden = false;
    el.innerHTML = top.map(function (x) {
      return '<span class="budget-legend-item">' + catDot(x.c) + esc(cn(x.c)) + ' ' + money(x.s) + '</span>';
    }).join('') + (items.length > 4 ? '<span class="budget-legend-more">…</span>' : '');
  }
  function dayCatRowHTML(c, spent, budget) {
    var level = budgetLevel(spent, budget);
    var left = budget - spent;
    var tail = budgetTail(left);
    var pct = budgetPct(spent, budget);
    return '<div class="budget-day-cat" id="budget-day-cat-' + c + '" data-category="' + c + '" data-budget-level="' + level + '">' +
      '<span class="budget-day-cat-name">' + catDot(c) + esc(cn(c)) + '</span>' +
      '<div class="budget-bar" data-budget-level="' + level + '" aria-hidden="true"><div class="budget-bar-fill" data-budget-level="' + level + '" style="width:' + Math.min(100, pct) + '%;background:' + catColor(c) + '"></div>' +
      (level === 'over' ? '<div class="budget-bar-over-tail"></div>' : '') + '</div>' +
      '<span class="budget-day-cat-amt">' + esc(T('b_daycat_line', { spent: money(spent), budget: money(budget), tail: tail })) + '</span>' +
      budgetStateTagHTML(spent, budget) + '</div>';
  }
  function renderBudgetDay() {
    var setup = $('budget-day-setup');
    var card = $('budget-day-card');
    if (!setup || !card) return;
    if (!hasAnyBudget()) {
      setup.hidden = false;
      card.hidden = true;
      return;
    }
    setup.hidden = true;
    card.hidden = false;
    var ym = todayISO().slice(0, 7);
    var monthlyBlock = $('budget-day-monthly');
    var onlyCat = $('budget-day-onlycat');
    var stateEl = $('budget-day-state');
    if (budgets.monthly) {
      monthlyBlock.hidden = false;
      onlyCat.hidden = true;
      var spent = monthSum(ym);
      var left = budgets.monthly - spent;
      var level = paintSegments($('budget-day-bar-fill'), ym, spent, budgets.monthly);
      card.className = 'budget-card budget-card-' + level;
      card.setAttribute('data-budget-level', level);
      $('budget-day-text').textContent = budgetText(spent, budgets.monthly);
      if (stateEl) {
        if (level === 'over') {
          stateEl.hidden = false;
          stateEl.className = 'budget-state-tag is-over';
          stateEl.textContent = T('b_state_over', { amt: money(spent - budgets.monthly) });
        } else if (level === 'warn') {
          stateEl.hidden = false;
          stateEl.className = 'budget-state-tag is-warn';
          stateEl.textContent = T('b_state_warn');
        } else {
          stateEl.hidden = true;
          stateEl.className = 'budget-state-tag';
          stateEl.textContent = '';
        }
      }
      paintLegend($('budget-day-legend'), ym);
      var days = remainingDaysInclToday(todayISO());
      if (left <= 0) {
        $('budget-day-pace').textContent = T('b_pace_none');
      } else {
        $('budget-day-pace').textContent = T('b_pace', { amt: money(Math.round(left / days)), days: days });
      }
    } else {
      monthlyBlock.hidden = true;
      onlyCat.hidden = true;
      card.className = 'budget-card';
      card.removeAttribute('data-budget-level');
    }
    var catsBox = $('budget-day-cats');
    if (catsBox) {
      var rows = [];
      CATEGORIES.forEach(function (c) {
        var b = catBudgetOf(c);
        if (!b) return;
        var st = monthSum(ym, c);
        rows.push({ c: c, spent: st, budget: b, pct: budgetPct(st, b) });
      });
      rows.sort(function (a, b) { return b.pct - a.pct; });
      var html = rows.map(function (r) { return dayCatRowHTML(r.c, r.spent, r.budget); }).join('');
      catsBox.innerHTML = html;
      onlyCat.hidden = true;
    }
  }
  function monthProgressHTML(spent, budget, fillId, color) {
    var level = budgetLevel(spent, budget);
    var pct = budgetPct(spent, budget);
    var left = budget - spent;
    var tail = budgetTail(left);
    var fillStyle = 'width:' + Math.min(100, pct) + '%';
    if (color) fillStyle += ';background:' + color;
    var idAttr = fillId ? ' id="' + fillId + '"' : '';
    return '<div class="budget-text-row"><div class="budget-text"' + (fillId === 'budget-month-bar-fill' ? ' id="budget-month-text-unused"' : '') + '>' + esc(T('b_cat_line', { spent: money(spent), budget: money(budget), pct: pct, tail: tail })) + '</div>' +
      budgetStateTagHTML(spent, budget) + '</div>' +
      '<div class="budget-bar" data-budget-level="' + level + '" aria-hidden="true"><div' + idAttr + ' class="budget-bar-fill" data-budget-level="' + level + '" style="' + fillStyle + '"></div>' +
      (level === 'over' ? '<div class="budget-bar-over-tail"></div>' : '') + '</div>';
  }
  function renderBudgetMonth() {
    var slot = $('budget-month-slot');
    if (!slot) return;
    if (!hasAnyBudget()) {
      slot.innerHTML = '<div id="budget-month-setup" class="budget-setup-card">' +
        '<button type="button" id="budget-month-setup-btn" class="budget-setup-btn">' + esc(T('b_set')) + '</button>' +
        '<div class="budget-setup-hint">' + esc(T('b_month_hint')) + '</div></div>';
      return;
    }
    var ym = monthAnchor;
    var html = '<div id="budget-month-card" class="budget-card">';
    html += '<div class="budget-month-head"><div class="section-title">' + esc(T('b_section')) + '</div>' +
      '<button type="button" id="budget-month-edit" class="budget-edit-btn">' + esc(T('b_edit')) + '</button></div>';
    if (budgets.monthly) {
      var spent = monthSum(ym);
      var level = budgetLevel(spent, budgets.monthly);
      html += '<div id="budget-month-monthly" data-budget-level="' + level + '">';
      html += '<div class="budget-text-row"><div class="budget-text" id="budget-month-text">' + budgetText(spent, budgets.monthly) + '</div>' + budgetStateTagHTML(spent, budgets.monthly) + '</div>';
      html += '<div class="budget-bar" data-budget-level="' + level + '" aria-hidden="true"><div id="budget-month-bar-fill" class="budget-bar-fill" data-budget-level="' + level + '" style="width:' + Math.min(100, budgetPct(spent, budgets.monthly)) + '%">' + segmentsHTML(ym, spent) + '</div>' + (level === 'over' ? '<div class="budget-bar-over-tail"></div>' : '') + '</div>';
      html += '<div class="budget-legend">' + CATEGORIES.map(function (c) { var amt = monthSum(ym, c); return amt > 0 ? '<span class="budget-legend-item">' + catDot(c) + esc(cn(c)) + ' ' + money(amt) + '</span>' : ''; }).join('') + '</div>';
      html += '</div>';
    }
    var catBits = '';
    CATEGORIES.forEach(function (c) {
      var b = catBudgetOf(c);
      if (!b) return;
      var st = monthSum(ym, c);
      var lv = budgetLevel(st, b);
      catBits += '<div class="budget-cat-item" id="budget-month-cat-' + c + '" data-category="' + c + '" data-budget-level="' + lv + '">' +
        '<div class="budget-cat-name">' + catDot(c) + esc(cn(c)) + '</div>' +
        '<div class="budget-text-row"><div class="budget-text">' + esc(T('b_cat_line', { spent: money(st), budget: money(b), pct: budgetPct(st, b), tail: budgetTail(b - st) })) + '</div>' + budgetStateTagHTML(st, b) + '</div>' +
        '<div class="budget-bar" data-budget-level="' + lv + '" aria-hidden="true"><div class="budget-bar-fill" data-budget-level="' + lv + '" style="width:' + Math.min(100, budgetPct(st, b)) + '%;background:' + catColor(c) + '"></div>' + (lv === 'over' ? '<div class="budget-bar-over-tail"></div>' : '') + '</div></div>';
    });
    if (catBits) html += '<div class="section-title" style="margin-top:12px">' + esc(T('b_cat_section')) + '</div>' + catBits;
    html += '</div>';
    slot.innerHTML = html;
  }
  function openBudgetSettings() {
    $('b-monthly').value = budgets.monthly ? budgets.monthly : '';
    var box = $('b-cat-fields');
    box.innerHTML = '';
    CATEGORIES.forEach(function (c) {
      var lab = document.createElement('label');
      var val = catBudgetOf(c);
      lab.innerHTML = catDot(c) + '<span>' + esc(T('b_cat_label', { name: cn(c) })) + '</span>';
      var input = document.createElement('input');
      input.type = 'number';
      input.inputMode = 'decimal';
      input.min = '0';
      input.step = '1';
      input.placeholder = T('b_cat_ph');
      input.id = 'b-cat-' + c;
      input.setAttribute('data-budget-cat', c);
      if (val) input.value = val;
      lab.appendChild(input);
      box.appendChild(lab);
    });
    $('budget-mask').hidden = false;
    setTimeout(function () { try { $('b-monthly').focus(); } catch (e) {} }, 50);
  }
  function closeBudgetSettings() { $('budget-mask').hidden = true; }
  $('budget-day-setup-btn').addEventListener('click', openBudgetSettings);
  $('budget-day-edit').addEventListener('click', openBudgetSettings);
  $('budget-month-slot').addEventListener('click', function (ev) {
    var btn = ev.target.closest && ev.target.closest('#budget-month-setup-btn, #budget-month-edit');
    if (btn) openBudgetSettings();
  });
  $('b-cancel').addEventListener('click', closeBudgetSettings);
  $('budget-form').addEventListener('submit', function (ev) {
    ev.preventDefault();
    var m = parseFloat($('b-monthly').value);
    budgets.monthly = (m > 0) ? m : null;
    var cats = {};
    CATEGORIES.forEach(function (c) {
      var el = $('b-cat-' + c);
      if (!el) return;
      var v = parseFloat(el.value);
      if (v > 0) cats[c] = v;
    });
    budgets.categories = cats;
    saveBudgets();
    closeBudgetSettings();
    renderAll();
    toast(T(hasAnyBudget() ? 'b_saved' : 'b_off'));
  });

  // ---------- 语言 ----------
  function paintLangUI() {
    var sel = $('lang-select');
    if (sel) sel.value = I.lang;
  }
  function refreshSelects() { // 已展开的表单里，类别下拉的显示名跟着语言走（value 是 key，不变）
    ['m-category', 'e-category', 'f-category', 's-category'].forEach(function (id) {
      var el = $(id); if (el && el.options.length) fillCategorySelect(el, el.value);
    });
  }
  function applyLanguage(lang) {
    I.set(lang);          // 存进 localStorage + 刷新所有 data-i18n 文案
    $('mic-hint').textContent = T('mic_hold');
    setStatus('');
    paintVersion();
    document.title = T('app_title');
    refreshTrialUI();
    refreshSelects();
    renderAll();
    paintLangUI();
    if (!$('pw-settings-mask').hidden) renderInvite();
  }
  $('lang-select').addEventListener('change', function (ev) {   // 语言下拉在「设置」面板里
    applyLanguage(ev.target.value);
  });

  // ---------- 启动 ----------
  I.init();            // 读 localStorage 里选过的语言；第一次启动按手机系统语言（中/日/英），其它退回中文
  paintLangUI();
  paintVersion();
  document.title = T('app_title');
  refreshTrialUI();
  access.sync().then(function () { refreshTrialUI(); if (LN) loadPrice(); });   // 合并钥匙串缓存 + StoreKit 订阅状态；顺便预取价格
  load();
  loadBudgets();
  seedIfNeeded();
  renderAll();
  sweepOrphanPhotos(); // [receipt]
})();
