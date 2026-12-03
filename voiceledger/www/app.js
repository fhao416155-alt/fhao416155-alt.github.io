/* 语音记账 · 自带版主逻辑（数据存本机 localStorage，不依赖任何服务器） */
(function () {
  'use strict';
  var P = window.LedgerParser;
  var CATEGORIES = P.CATEGORIES;
  /* 11 个固定分类色：大乱斗调色、深色卡上能看清；避开状态用的金/琥珀（#F5B71E）和警戒红（#E8452A） */
  var CAT_COLORS = {
    '吃饭': '#FF8C42',
    '交通': '#3D9BFF',
    '购物': '#C77DFF',
    '水费': '#2EC9C0',
    '电费': '#B6E85A',
    '网费': '#7B6CFF',
    '煤气费': '#E8A070',
    '电话费': '#F070C0',
    '娱乐': '#5EDC7A',
    '医疗': '#FF9EC0',
    '其他': '#8FA0B8'
  };
  function catColor(c) { return CAT_COLORS[c] || CAT_COLORS['其他']; }
  function catDot(c) { return '<i class="cat-dot" style="background:' + catColor(c) + '" data-category="' + String(c).replace(/"/g,'') + '"></i>'; }
  function budgetStateTagHTML(spent, budget) {
    if (!(budget > 0)) return '';
    var level = budgetLevel(spent, budget);
    if (level === 'over') return '<span class="budget-state-tag is-over">❗ 超了 ' + money(spent - budget) + '</span>';
    if (level === 'warn') return '<span class="budget-state-tag is-warn">快超了</span>';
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
  var loadOk = true; // [receipt] localStorage 读失败时不许清理照片库
  function load() {
    try { expenses = JSON.parse(localStorage.getItem(LS_KEY) || '[]'); } catch (e) { expenses = []; loadOk = false; }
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
    return '<span class="photo-badge" role="img" title="有收据照片" aria-label="有收据照片，共 ' + n + ' 张">' + CAMERA_SVG + (n > 1 ? '<i>' + n + '</i>' : '') + '</span>';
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
      if (!db) { photoMem[id] = data; if (!photoWarned) { photoWarned = true; toast('这台设备存不了照片，照片只能临时保留'); } return; }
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
      '<div class="photo-field-head"><span class="photo-field-title">' + CAMERA_SVG + ' 收据照片（可选）</span><span class="photo-field-status" id="' + rootId + '-status"></span></div>' +
      '<div class="photo-thumbs" id="' + rootId + '-thumbs"></div>' +
      '<div class="photo-actions">' +
      '<button type="button" class="ghost-btn photo-btn" id="' + rootId + '-cam">' + CAMERA_SVG + ' 拍照</button>' +
      '<button type="button" class="ghost-btn photo-btn" id="' + rootId + '-lib">' + LIB_SVG + ' 相册</button>' +
      '</div>' +
      '<input type="file" accept="image/*" capture="environment" hidden id="' + rootId + '-cam-input">' +
      '<input type="file" accept="image/*" hidden id="' + rootId + '-lib-input">';
    var thumbs = $(rootId + '-thumbs'), status = $(rootId + '-status');
    var inputs = { camera: $(rootId + '-cam-input'), library: $(rootId + '-lib-input') };

    function setStatus(t) { status.textContent = t || ''; }
    function changed() { render(); if (self.onChange) self.onChange(); }
    function render() {
      thumbs.innerHTML = '';
      items.forEach(function (it, i) {
        var d = document.createElement('div');
        d.className = 'photo-thumb';
        d.innerHTML = '<img alt="收据照片 ' + (i + 1) + '"><button type="button" class="photo-thumb-del" aria-label="删除这张照片">×</button>';
        var img = d.querySelector('img');
        function show(data) { if (data) img.src = data; else { d.classList.add('missing'); img.removeAttribute('src'); d.insertAdjacentHTML('afterbegin', '<span class="photo-missing">照片丢了</span>'); } }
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
      if (/denied|permission|authori/i.test(m)) toast('没有相机/相册权限，请到 设置 里允许喵喵爱记账');
      else toast('这张照片没能读出来，换一张试试');
    }
    // source: 'camera' | 'library'；replaceIdx: 换掉第几张（-1 = 新增）
    self.request = function (source, replaceIdx) {
      if (busy) return;
      pendingIdx = replaceIdx == null ? -1 : replaceIdx;
      if (pendingIdx < 0 && items.length >= PHOTO_MAX_COUNT) { toast('最多放 ' + PHOTO_MAX_COUNT + ' 张照片'); return; }
      var cam = nativeCamera();
      if (cam) {
        busy = true; setStatus('处理中…');
        cam.getPhoto({
          quality: 85, resultType: 'dataUrl', source: source === 'camera' ? 'CAMERA' : 'PHOTOS',
          width: PHOTO_MAX_EDGE, height: PHOTO_MAX_EDGE, correctOrientation: true, saveToGallery: false, allowEditing: false,
          promptLabelHeader: '收据照片', promptLabelPhoto: '相册', promptLabelPicture: '拍照', promptLabelCancel: '取消'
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
        busy = true; setStatus('处理中…');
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
        if (failed) toast('有 ' + failed + ' 张照片没存上（空间不够？），账已记');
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
        '<div class="entry-main"><div class="entry-note">' + esc(e.note || e.category) + '</div><div class="entry-sub"><span class="cat-tag">' + catDot(e.category) + esc(e.category) + '</span> · ' + (e.payment === 'cash' ? '现金付款' : '手机付款') + '</div></div>' +
        (hasPhoto(e) ? photoBadgeHTML(e) : '') +
        '<div class="entry-amount">' + money(e.amount) + '</div></div>';
    }).join('');
    var chip = withPhoto ? '<button type="button" class="photo-filter-chip' + (only ? ' on' : '') + '" data-photo-filter="' + scope + '" aria-pressed="' + only + '">' + CAMERA_SVG + ' 只看有照片的（' + withPhoto + '）</button>' : '';
    return '<div class="stat-card range-list" id="' + scope + '-entries"><div class="range-list-head"><div class="section-title">' + (scope === 'week' ? '本周的账' : '本月的账') + '（共 ' + list.length + ' 笔）</div>' + chip + '</div>' +
      (rows || '<div class="empty-tip">' + (list.length ? '这段时间没有带照片的账' : '这段时间还没有账') + '</div>') + '</div>';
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
        Object.keys(raw.categories).forEach(function (k) {
          var v = +raw.categories[k];
          if (v > 0) budgets.categories[k] = v;
        });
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
  var lastPhotoId = null;
  $('toast-undo').addEventListener('click', function () {
    if (lastAddedId) {
      var gone = expenses.filter(function (e) { return e.id === lastAddedId; });
      expenses = expenses.filter(function (e) { return e.id !== lastAddedId; });
      gone.forEach(dropEntryPhotos);
      save(); renderAll();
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
      if (c.kind === '100') showBudgetToast('超出预算啦喵！');
      else showBudgetToast('这个月已经花了 ' + c.pct + '%，省着点喵～');
    }
    list = crossingsFor(beforeCat, afterCat, catBudgetOf(category));
    for (i = 0; i < list.length; i++) {
      c = list[i];
      if (c.kind === '100') showBudgetToast(category + '超出预算啦喵！');
      else showBudgetToast(category + '已经花了 ' + c.pct + '%，省着点喵～');
    }
  }
  function checkBudgetAfterChange(ym, category, beforeTotal, beforeCat) {
    emitBudgetToasts(ym, category, beforeTotal, monthSum(ym), beforeCat, monthSum(ym, category));
  }

  // ---------- 记账 ----------
  function describe(e) {
    var when = e.date === todayISO() ? '今天' : dateLabel(e.date);
    return '已记一笔：' + (e.note || e.category) + ' ' + money(e.amount) + '（' + when + '）';
  }
  function addExpense(fields) {
    var ym = (fields.date || todayISO()).slice(0, 7);
    var cat = fields.category;
    var beforeTotal = monthSum(ym);
    var beforeCat = monthSum(ym, cat);
    var e = {
      id: uid(),
      amount: fields.amount, category: fields.category, note: fields.note || '',
      payment: fields.payment, date: fields.date, raw: fields.raw || '',
      createdAt: Date.now()
    };
    if (fields.photos && fields.photos.length) e.photos = fields.photos.slice(); // [receipt]
    expenses.push(e); save();
    viewDate = e.date;
    renderAll();
    toast(describe(e), e.id, hasPhoto(e) ? null : e.id); // [receipt]
    checkBudgetAfterChange(ym, cat, beforeTotal, beforeCat);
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
    if (!list.length) { box.innerHTML = '<div class="empty-tip">这一天还没有账</div>'; renderBudgetDay(); return; }
    list.forEach(function (e) {
      var div = document.createElement('div');
      div.className = 'entry' + (hasPhoto(e) ? ' has-photo' : '');
      var sub = e.category + ' · ' + (e.payment === 'cash' ? '现金付款' : '手机付款');
      var entryDay = new Intl.DateTimeFormat('zh-CN', { timeZone: 'Asia/Tokyo', year: 'numeric', month: 'numeric', day: 'numeric' }).format(new Date(e.createdAt));
      var viewDay = new Intl.DateTimeFormat('zh-CN', { timeZone: 'Asia/Tokyo', year: 'numeric', month: 'numeric', day: 'numeric' }).format(parseISO(e.date));
      if (entryDay !== viewDay) sub += ' · ' + fullTimeLabel(e.createdAt) + ' 录入';
      div.innerHTML = '<div class="entry-time"></div><div class="entry-main"><div class="entry-note"></div><div class="entry-sub"></div></div>' + (hasPhoto(e) ? photoBadgeHTML(e) : '') + '<div class="entry-amount"></div>';
      div.querySelector('.entry-time').textContent = timeLabel(e.createdAt);
      div.querySelector('.entry-note').textContent = e.note || e.category;
      div.querySelector('.entry-sub').innerHTML = '<span class="cat-tag">' + catDot(e.category) + esc(e.category) + '</span> · ' + esc(e.payment === 'cash' ? '现金付款' : '手机付款') + (sub.indexOf('录入') !== -1 ? ' · ' + esc(sub.split(' · ').slice(2).join(' · ')) : '');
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
      .map(function (c) { return '<div class="cat-row"><span class="cat-tag">' + catDot(c) + c + '</span><span class="amt">' + money(map[c]) + '</span></div>'; }).join('');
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
      var aria = '查看' + dateLabel(d.iso) + '的账';
      return '<button type="button" class="bar-col tappable" data-jump-day="' + d.iso + '" aria-label="' + aria + '"><div class="bar-value">' + (d.sum ? Math.round(d.sum) : '') + '</div><div class="bar" style="height:' + h + 'px"></div><div class="bar-label">周' + lbl + '</div></button>';
    }).join('');
    var dayRows = days.filter(function (d) { return d.sum > 0; }).map(function (d) {
      var aria = '查看' + dateLabel(d.iso) + '的账';
      return '<button type="button" class="month-row tappable" data-jump-day="' + d.iso + '" aria-label="' + aria + '"><span>' + dateLabel(d.iso) + '</span><span class="amt">' + money(d.sum) + '</span></button>';
    }).join('');
    $('week-body').innerHTML =
      '<div class="stat-card"><div class="stat-sub">本周总花费</div><div class="stat-total">' + money(total) + '</div>' +
      '<div class="bars">' + bars + '</div></div>' +
      '<div style="margin-top:14px">' + paySplitHTML(list) + '</div>' +
      (dayRows ? '<div class="stat-card"><div class="section-title">按天</div>' + dayRows + '</div>' : '') +
      categoryHTML(list) + rangeListHTML('week', list);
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
    $('year-title').textContent = yearAnchor + '年';
    var list = inRange(yearAnchor + '-01-01', yearAnchor + '-12-31');
    var total = sum(list);
    var rows = '', monthsWithData = 0, i, mm, ml, ms;
    for (i = 1; i <= 12; i++) {
      mm = yearAnchor + '-' + pad(i);
      ml = list.filter(function (e) { return e.date.slice(0, 7) === mm; });
      ms = sum(ml);
      if (ms > 0) monthsWithData++;
      rows += '<button type="button" class="month-row tappable" data-jump-month="' + mm + '" aria-label="查看' + i + '月统计"><span>' + i + '月</span><span class="amt">' + (ms ? money(ms) : '—') + '</span></button>';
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
  function showTab(tab) {
    document.querySelectorAll('.tabbar button').forEach(function (b) {
      b.classList.toggle('on', b.dataset.tab === tab);
    });
    ['day', 'week', 'month', 'year'].forEach(function (t) { $('view-' + t).hidden = t !== tab; });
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
  document.querySelectorAll('.tabbar button').forEach(function (btn) {
    btn.addEventListener('click', function () { showTab(btn.dataset.tab); });
  });
  bindJump($('week-body'));
  bindJump($('month-body'));
  bindJump($('year-body'));
  bindRangeList($('week-body'));
  bindRangeList($('month-body'));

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
    manualPhoto.clear(); // [receipt]
  });
  $('manual-form').addEventListener('submit', function (ev) {
    ev.preventDefault();
    var form = this;
    var amt = parseFloat($('m-amount').value);
    if (!(amt > 0)) return;
    var fields = {
      amount: amt, note: $('m-note').value.trim(), category: $('m-category').value,
      payment: manualPay.get(), date: $('m-date').value || todayISO(), raw: ''
    };
    form.reset(); form.hidden = true;
    manualPhoto.commit().then(function (ids) { fields.photos = ids; addExpense(fields); manualPhoto.clear(); });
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
    editPhoto.setIds(e.photos || []); // [receipt]
    $('edit-mask').hidden = false;
  }
  $('e-cancel').addEventListener('click', function () { $('edit-mask').hidden = true; editPhoto.clear(); });
  $('e-delete').addEventListener('click', function () {
    var gone = expenses.filter(function (x) { return x.id === editingId; });
    expenses = expenses.filter(function (x) { return x.id !== editingId; });
    gone.forEach(dropEntryPhotos); // [receipt] 删账就删照片
    save(); $('edit-mask').hidden = true; editPhoto.clear(); renderAll(); toast('已删除');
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
    e.date = newDate; e.payment = editPay.get();
    editPhoto.commit().then(function (ids) { // [receipt]
      if (ids.length) e.photos = ids; else delete e.photos;
      save(); $('edit-mask').hidden = true; editPhoto.clear(); viewDate = e.date; renderAll(); toast('已改好');
      checkBudgetAfterChange(ym, newCat, beforeTotal, beforeCat);
    });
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
    fillPhoto.clear(); // [receipt]
    $('fill-mask').hidden = false;
    setTimeout(function () { $('f-amount').focus(); }, 50);
  }
  $('f-cancel').addEventListener('click', function () { $('fill-mask').hidden = true; fillPhoto.clear(); });
  $('fill-form').addEventListener('submit', function (ev) {
    ev.preventDefault();
    var amt = parseFloat($('f-amount').value);
    if (!(amt > 0)) return;
    var fields = {
      amount: amt, note: $('f-note').value.trim(), category: $('f-category').value,
      payment: fillPay.get(), date: $('f-date').value || todayISO(), raw: fillParsed ? fillParsed.raw : ''
    };
    $('fill-mask').hidden = true;
    fillPhoto.commit().then(function (ids) { fields.photos = ids; addExpense(fields); fillPhoto.clear(); });
  });

  // ---------- 拍小票记账：拍/选一张小票 → 本机 OCR（Apple Vision，离线免费）→ 确认表 → 记账 ----------
  var scanPay = payToggleWire('s-pay');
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
    var work = pl.recognize({ image: String(dataUrl).replace(/^data:[^,]*,/, '') }).then(function (r) { return (r && r.text) || ''; });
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
    fillCategorySelect($('s-category'), (parsed && parsed.category) || '购物');
    scanDot();
    $('s-note').value = (parsed && parsed.note) || '';
    $('s-date').value = (parsed && parsed.date) || todayISO();
    scanPay.set((parsed && parsed.payment) || 'mobile');
    var st = $('scan-state');
    if (amt != null) { st.textContent = '认出合计 ' + money(amt) + '，请核对再记账'; st.setAttribute('data-state', 'ok'); }
    else if (ocrText === null) { st.textContent = '这台设备暂时不能认字，请手动填金额'; st.setAttribute('data-state', 'none'); }
    else { st.textContent = '没认出金额，请手动填一下'; st.setAttribute('data-state', 'none'); }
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
      toast('这张照片没能读出来，换一张试试');
    });
  }
  var scanBusyNow = false;
  function startScan() {
    if (scanBusyNow) return;
    var cam = nativeCamera();
    if (cam) {
      scanBusyNow = true;
      cam.getPhoto({
        quality: 90, resultType: 'dataUrl', source: 'PROMPT',
        width: 2400, height: 2400, correctOrientation: true, saveToGallery: false, allowEditing: false,
        promptLabelHeader: '拍小票', promptLabelPhoto: '相册', promptLabelPicture: '拍照', promptLabelCancel: '取消'
      }).then(function (r) { return processScanPhoto(r.dataUrl); }, function (err) {
        var m = String(err && err.message || err || '');
        if (/cancel/i.test(m)) return;
        if (/denied|permission|authori/i.test(m)) toast('没有相机/相册权限，请到 设置 里允许喵喵爱记账');
        else toast('这张照片没能读出来，换一张试试');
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
      URL.revokeObjectURL(url); setScanBusy(false); toast('这张照片没能读出来，换一张试试');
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
      payment: scanPay.get(), date: $('s-date').value || todayISO(), raw: '拍小票'
    };
    var data = scanDraft.data, id = newPhotoId();
    $('scan-mask').hidden = true; scanDraft = null;
    photoPut(id, data).then(function () { fields.photos = [id]; addExpense(fields); });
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
    $('mic-hint').textContent = '正在听…松开记账';
    setStatus(''); $('mic-live').textContent = '';
    if (SR) nativeBegin(); else webStart();
    if (!SR && !WebSR) { holding = false; setStatus('这个环境用不了语音，请用打字记账'); }
  }
  function pressEnd(ev) {
    if (ev) ev.preventDefault();
    if (!holding) return;
    holding = false;
    $('mic-btn').classList.remove('recording');
    $('mic-hint').textContent = '按住说话';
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

  // ---------- 预算界面 ----------
  function fillBar(el, spent, budget) {
    var level = budgetLevel(spent, budget);
    el.style.width = Math.min(100, budgetPct(spent, budget)) + '%';
    el.className = 'budget-bar-fill';
    el.setAttribute('data-budget-level', level);
    return level;
  }
  function budgetText(spent, budget) {
    var left = budget - spent;
    if (left >= 0) return '本月已花 ' + money(spent) + '／预算 ' + money(budget) + '，还剩 ' + money(left);
    return '本月已花 ' + money(spent) + '／预算 ' + money(budget) + '，超了 ' + money(-left);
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
      return '<span class="budget-legend-item">' + catDot(x.c) + x.c + ' ' + money(x.s) + '</span>';
    }).join('') + (items.length > 4 ? '<span class="budget-legend-more">…</span>' : '');
  }
  function dayCatRowHTML(c, spent, budget) {
    var level = budgetLevel(spent, budget);
    var left = budget - spent;
    var tail = left >= 0 ? '还剩 ' + money(left) : '超了 ' + money(-left);
    var pct = budgetPct(spent, budget);
    return '<div class="budget-day-cat" id="budget-day-cat-' + c + '" data-category="' + c + '" data-budget-level="' + level + '">' +
      '<span class="budget-day-cat-name">' + catDot(c) + c + '</span>' +
      '<div class="budget-bar" data-budget-level="' + level + '" aria-hidden="true"><div class="budget-bar-fill" data-budget-level="' + level + '" style="width:' + Math.min(100, pct) + '%;background:' + catColor(c) + '"></div>' +
      (level === 'over' ? '<div class="budget-bar-over-tail"></div>' : '') + '</div>' +
      '<span class="budget-day-cat-amt">已花 ' + money(spent) + '／' + money(budget) + '，' + tail + '</span>' +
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
          stateEl.textContent = '❗ 超了 ' + money(spent - budgets.monthly);
        } else if (level === 'warn') {
          stateEl.hidden = false;
          stateEl.className = 'budget-state-tag is-warn';
          stateEl.textContent = '快超了';
        } else {
          stateEl.hidden = true;
          stateEl.className = 'budget-state-tag';
          stateEl.textContent = '';
        }
      }
      paintLegend($('budget-day-legend'), ym);
      var days = remainingDaysInclToday(todayISO());
      if (left <= 0) {
        $('budget-day-pace').textContent = '这个月已经没余额了，先省着点喵';
      } else {
        $('budget-day-pace').textContent = '每天还能花 ' + money(Math.round(left / days)) + '（含今天还剩 ' + days + ' 天）';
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
      var hiddenN = 0;
      if (rows.length > 3) {
        hiddenN = rows.length - 3;
        rows = rows.slice(0, 3);
      }
      var html = rows.map(function (r) { return dayCatRowHTML(r.c, r.spent, r.budget); }).join('');
      if (hiddenN) html += '<button type="button" class="budget-day-more" id="budget-day-more">还有' + hiddenN + '项</button>';
      catsBox.innerHTML = html;
      onlyCat.hidden = true;
    }
  }
  function monthProgressHTML(spent, budget, fillId, color) {
    var level = budgetLevel(spent, budget);
    var pct = budgetPct(spent, budget);
    var left = budget - spent;
    var tail = left >= 0 ? '还剩 ' + money(left) : '超了 ' + money(-left);
    var fillStyle = 'width:' + Math.min(100, pct) + '%';
    if (color) fillStyle += ';background:' + color;
    var idAttr = fillId ? ' id="' + fillId + '"' : '';
    return '<div class="budget-text-row"><div class="budget-text"' + (fillId === 'budget-month-bar-fill' ? ' id="budget-month-text-unused"' : '') + '>已花 ' + money(spent) + '／' + money(budget) + '（' + pct + '%），' + tail + '</div>' +
      budgetStateTagHTML(spent, budget) + '</div>' +
      '<div class="budget-bar" data-budget-level="' + level + '" aria-hidden="true"><div' + idAttr + ' class="budget-bar-fill" data-budget-level="' + level + '" style="' + fillStyle + '"></div>' +
      (level === 'over' ? '<div class="budget-bar-over-tail"></div>' : '') + '</div>';
  }
  function renderBudgetMonth() {
    var slot = $('budget-month-slot');
    if (!slot) return;
    if (!hasAnyBudget()) {
      slot.innerHTML = '<div id="budget-month-setup" class="budget-setup-card">' +
        '<button type="button" id="budget-month-setup-btn" class="budget-setup-btn">设置预算</button>' +
        '<div class="budget-setup-hint">设好总预算和分类预算后，这里会显示进度</div></div>';
      return;
    }
    var ym = monthAnchor;
    var html = '<div id="budget-month-card" class="budget-card">';
    html += '<div class="budget-month-head"><div class="section-title">预算</div>' +
      '<button type="button" id="budget-month-edit" class="budget-edit-btn">改预算</button></div>';
    if (budgets.monthly) {
      var spent = monthSum(ym);
      var level = budgetLevel(spent, budgets.monthly);
      html += '<div id="budget-month-monthly" data-budget-level="' + level + '">';
      html += '<div class="budget-text-row"><div class="budget-text" id="budget-month-text">' + budgetText(spent, budgets.monthly) + '</div>' + budgetStateTagHTML(spent, budgets.monthly) + '</div>';
      html += '<div class="budget-bar" data-budget-level="' + level + '" aria-hidden="true"><div id="budget-month-bar-fill" class="budget-bar-fill" data-budget-level="' + level + '" style="width:' + Math.min(100, budgetPct(spent, budgets.monthly)) + '%">' + segmentsHTML(ym, spent) + '</div>' + (level === 'over' ? '<div class="budget-bar-over-tail"></div>' : '') + '</div>';
      html += '<div class="budget-legend">' + CATEGORIES.map(function (c) { var amt = monthSum(ym, c); return amt > 0 ? '<span class="budget-legend-item">' + catDot(c) + c + ' ' + money(amt) + '</span>' : ''; }).join('') + '</div>';
      html += '</div>';
    }
    var catBits = '';
    CATEGORIES.forEach(function (c) {
      var b = catBudgetOf(c);
      if (!b) return;
      var st = monthSum(ym, c);
      var lv = budgetLevel(st, b);
      catBits += '<div class="budget-cat-item" id="budget-month-cat-' + c + '" data-category="' + c + '" data-budget-level="' + lv + '">' +
        '<div class="budget-cat-name">' + catDot(c) + c + '</div>' +
        '<div class="budget-text-row"><div class="budget-text">已花 ' + money(st) + '／' + money(b) + '（' + budgetPct(st, b) + '%），' + (st <= b ? '还剩 ' + money(b - st) : '超了 ' + money(st - b)) + '</div>' + budgetStateTagHTML(st, b) + '</div>' +
        '<div class="budget-bar" data-budget-level="' + lv + '" aria-hidden="true"><div class="budget-bar-fill" data-budget-level="' + lv + '" style="width:' + Math.min(100, budgetPct(st, b)) + '%;background:' + catColor(c) + '"></div>' + (lv === 'over' ? '<div class="budget-bar-over-tail"></div>' : '') + '</div></div>';
    });
    if (catBits) html += '<div class="section-title" style="margin-top:12px">分类预算</div>' + catBits;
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
      lab.innerHTML = catDot(c) + '<span>' + c + '（¥）</span>';
      var input = document.createElement('input');
      input.type = 'number';
      input.inputMode = 'decimal';
      input.min = '0';
      input.step = '1';
      input.placeholder = '不设';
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
  $('budget-day-cats').addEventListener('click', function (ev) {
    var more = ev.target.closest && ev.target.closest('#budget-day-more, .budget-day-more');
    if (more) openBudgetSettings();
  });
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
    toast(hasAnyBudget() ? '预算已保存' : '已关掉预算');
  });

  // ---------- 启动 ----------
  load();
  loadBudgets();
  seedIfNeeded();
  renderAll();
  sweepOrphanPhotos(); // [receipt]
})();
