/* 主题皮肤：一键整套换肤 + 自选照片背景（照片只存在手机本地 localStorage，不上传） */
(function () {
  'use strict';
  var SKINS = ['cream', 'sakura', 'matcha', 'sky', 'caramel', 'night'];
  var ALL = SKINS.concat(['photo']);
  var META = { cream: '#2B1B3D', sakura: '#FBDCE8', matcha: '#E3EFD2', sky: '#D4ECFB', caramel: '#F6E2C0', night: '#2A2566' };
  var LS_THEME = 'vl_theme', LS_SKIN = 'vl_skin', LS_PHOTO = 'vl_theme_photo';
  var root = document.documentElement;

  function lsGet(k) { try { return localStorage.getItem(k); } catch (e) { return null; } }
  function lsSet(k, v) { try { localStorage.setItem(k, v); return true; } catch (e) { return false; } }

  var theme = lsGet(LS_THEME) || 'cream';
  if (ALL.indexOf(theme) < 0) theme = 'cream';
  var skin = theme === 'photo' ? (lsGet(LS_SKIN) || 'cream') : theme;
  if (SKINS.indexOf(skin) < 0) skin = 'cream';
  var photo = lsGet(LS_PHOTO) || '';
  if (theme === 'photo' && !photo) { theme = skin; }

  function T(k) { try { return window.I18N ? window.I18N.t(k) : k; } catch (e) { return k; } }

  // ---------- 小猫图片 ----------
  function catSrc(img) {
    var orig = img.getAttribute('data-cat-orig');
    if (!orig) { orig = img.getAttribute('src'); img.setAttribute('data-cat-orig', orig); }
    if (skin === 'cream') return orig;
    var pose = null;
    if (img.classList.contains('avatar-cat') || img.classList.contains('pw-cat')) pose = 'face';
    else if (img.classList.contains('peek-cat') || img.classList.contains('view-peek')) pose = 'peek';
    else if (img.classList.contains('scan-cat')) pose = 'receipt';
    else if (img.classList.contains('mic-cat')) pose = 'mic';
    return pose ? 'assets/themes/' + pose + '_' + skin + '.webp' : orig;
  }
  function swapCats() {
    var imgs = document.querySelectorAll('img.avatar-cat, img.pw-cat, img.peek-cat, img.view-peek, img.mic-cat');
    for (var i = 0; i < imgs.length; i++) {
      var s = catSrc(imgs[i]);
      if (imgs[i].getAttribute('src') !== s) imgs[i].setAttribute('src', s);
    }
  }

  // ---------- 背景装饰 ----------
  var deco = null;
  function svgUri(s) { return 'url("data:image/svg+xml,' + encodeURIComponent(s) + '")'; }
  var PETAL = svgUri('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 20"><path d="M10 1c5 3 7 8 5 13-1 3-3 5-5 5s-4-2-5-5C3 9 5 4 10 1z" fill="#F7A8C6"/><path d="M10 5c0 4 0 8 0 12" stroke="#F48BB3" stroke-width="1"/></svg>');
  var LEAF = svgUri('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 30 16"><path d="M1 14C6 4 18 0 29 2c-4 9-16 14-28 12z" fill="#7FB25E"/><path d="M3 13C10 9 18 5 27 3" stroke="#4F7F36" stroke-width="1"/></svg>');
  var CLOUD = svgUri('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 60 32"><path d="M12 28a9 9 0 0 1-1-18A13 13 0 0 1 36 7a9 9 0 0 1 13 8 7 7 0 0 1-2 13z" fill="#FFFFFF" stroke="#BFE0F5" stroke-width="2"/></svg>');
  var STAR = svgUri('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="M12 1l3 7.5 8 .6-6.2 5.2 2 7.7L12 17.8 5.2 22l2-7.7L1 9.1l8-.6z" fill="#FFE6A3"/></svg>');
  var SPARK = svgUri('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="M12 0c1 7 5 11 12 12-7 1-11 5-12 12-1-7-5-11-12-12 7-1 11-5 12-12z" fill="#FFF4CC"/></svg>');
  var TAPE = svgUri('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 60 20"><path d="M2 1h56l-2 9 2 9H2l2-9z" fill="#E8B06E" opacity=".75"/><path d="M8 1v18M16 1v18M24 1v18M32 1v18M40 1v18M48 1v18" stroke="#fff" stroke-opacity=".35" stroke-width="2"/></svg>');

  function addDeco(opts) {
    var el = document.createElement('i');
    el.className = 'td';
    el.style.backgroundImage = opts.img;
    el.style.width = opts.w + 'px'; el.style.height = (opts.h || opts.w) + 'px';
    if (opts.left != null) el.style.left = opts.left;
    if (opts.right != null) el.style.right = opts.right;
    if (opts.top != null) el.style.top = opts.top;
    if (opts.bottom != null) el.style.bottom = opts.bottom;
    if (opts.o != null) el.style.setProperty('--td-o', opts.o);
    if (opts.anim) el.style.animation = opts.anim;
    if (opts.rot) el.style.transform = 'rotate(' + opts.rot + 'deg)';
    deco.appendChild(el);
  }
  function buildDeco() {
    if (!deco) return;
    deco.innerHTML = '';
    var i;
    if (skin === 'sakura') {
      var xs = ['2%', '14%', '86%', '94%', '6%', '90%'];
      for (i = 0; i < xs.length; i++) addDeco({ img: PETAL, w: 12 + (i % 3) * 4, left: xs[i], top: '0', o: .75, anim: 'td-fall ' + (11 + i * 2.3) + 's linear ' + (-i * 3.1) + 's infinite' });
    } else if (skin === 'matcha') {
      addDeco({ img: LEAF, w: 30, h: 16, left: '3%', top: '38%', o: .7, anim: 'td-sway 5s ease-in-out infinite' });
      addDeco({ img: LEAF, w: 24, h: 13, right: '4%', top: '55%', o: .65, rot: 160, anim: 'td-sway 6s ease-in-out -2s infinite' });
      addDeco({ img: LEAF, w: 22, h: 12, left: '8%', top: '78%', o: .55, rot: 20, anim: 'td-sway 7s ease-in-out -1s infinite' });
    } else if (skin === 'sky') {
      addDeco({ img: CLOUD, w: 54, h: 29, left: '-6px', top: '46%', o: .8, anim: 'td-drift 9s ease-in-out infinite' });
      addDeco({ img: CLOUD, w: 44, h: 24, right: '-4px', top: '66%', o: .75, anim: 'td-drift 11s ease-in-out -4s infinite' });
      var bx = ['6%', '92%', '4%', '95%'];
      for (i = 0; i < bx.length; i++) {
        var b = document.createElement('i');
        b.className = 'td';
        var sz = 10 + (i % 3) * 5;
        b.style.width = sz + 'px'; b.style.height = sz + 'px'; b.style.borderRadius = '50%';
        b.style.left = bx[i]; b.style.bottom = '-20px';
        b.style.border = '1.5px solid rgba(255,255,255,.9)';
        b.style.background = 'radial-gradient(circle at 32% 30%, rgba(255,255,255,.95), rgba(190,225,250,.35) 60%, rgba(255,255,255,.15))';
        b.style.setProperty('--td-o', .8);
        b.style.animation = 'td-rise ' + (10 + i * 2.5) + 's linear ' + (-i * 3.7) + 's infinite';
        deco.appendChild(b);
      }
    } else if (skin === 'caramel') {
      addDeco({ img: STAR, w: 16, right: '5%', top: '40%', o: .8, anim: 'td-twinkle 3.6s ease-in-out infinite' });
      addDeco({ img: STAR, w: 12, left: '4%', top: '60%', o: .7, anim: 'td-twinkle 4.2s ease-in-out -1.5s infinite' });
      addDeco({ img: TAPE, w: 52, h: 17, left: '-10px', top: '30%', rot: -35, o: .7 });
      addDeco({ img: TAPE, w: 52, h: 17, right: '-10px', top: '84%', rot: 35, o: .7 });
    } else if (skin === 'night') {
      var pts = [['4%', '30%'], ['93%', '36%'], ['6%', '62%'], ['92%', '70%'], ['10%', '88%'], ['88%', '90%'], ['50%', '12%']];
      for (i = 0; i < pts.length; i++) addDeco({ img: i % 2 ? SPARK : STAR, w: 10 + (i % 3) * 4, left: pts[i][0], top: pts[i][1], o: .9, anim: 'td-twinkle ' + (2.6 + i * .5) + 's ease-in-out ' + (-i * .7) + 's infinite' });
    }
  }

  // ---------- 应用 ----------
  function apply(animate) {
    if (animate) {
      root.classList.add('theme-anim');
      clearTimeout(apply._t);
      apply._t = setTimeout(function () { root.classList.remove('theme-anim'); }, 450);
    }
    root.setAttribute('data-skin', skin);
    root.setAttribute('data-theme', theme);
    if (theme === 'photo' && photo) root.style.setProperty('--photo-bg', 'url("' + photo + '")');
    else if (photo) root.style.setProperty('--photo-bg', 'url("' + photo + '")');
    var meta = document.querySelector('meta[name="theme-color"]');
    if (meta) meta.setAttribute('content', theme === 'photo' ? (skin === 'night' || skin === 'cream' ? '#3A3450' : META[skin]) : META[skin]);
    swapCats();
    buildDeco();
    paintUI();
  }

  function setTheme(id) {
    if (ALL.indexOf(id) < 0) return;
    if (id === 'photo') {
      if (!photo) { pickPhoto(); return; }
      theme = 'photo';
    } else {
      theme = id; skin = id;
      lsSet(LS_SKIN, skin);
    }
    lsSet(LS_THEME, theme);
    apply(true);
  }

  // ---------- 照片 ----------
  function pickPhoto() { var inp = document.getElementById('theme-photo-input'); if (inp) { inp.value = ''; inp.click(); } }
  function handleFile(file) {
    if (!file) return;
    var url = URL.createObjectURL(file);
    var im = new Image();
    im.onload = function () {
      try {
        var maxW = 900, maxH = 1800;
        var s = Math.min(1, maxW / im.width, maxH / im.height);
        // 竖屏手机：按覆盖裁切，保留中间
        var cw = Math.round(im.width * s), ch = Math.round(im.height * s);
        var c = document.createElement('canvas'); c.width = cw; c.height = ch;
        var ctx = c.getContext('2d');
        ctx.fillStyle = '#ffffff'; ctx.fillRect(0, 0, cw, ch);
        ctx.drawImage(im, 0, 0, cw, ch);
        var data = c.toDataURL('image/jpeg', 0.82);
        if (!lsSet(LS_PHOTO, data)) {
          data = c.toDataURL('image/jpeg', 0.6);
          if (!lsSet(LS_PHOTO, data)) { alert(T('theme_photo_fail')); URL.revokeObjectURL(url); return; }
        }
        photo = data;
        if (theme !== 'photo') { lsSet(LS_SKIN, skin); }
        theme = 'photo';
        lsSet(LS_THEME, theme);
        apply(true);
      } catch (e) { alert(T('theme_photo_fail')); }
      URL.revokeObjectURL(url);
    };
    im.onerror = function () { URL.revokeObjectURL(url); alert(T('theme_photo_fail')); };
    im.src = url;
  }
  function removePhoto() {
    try { localStorage.removeItem(LS_PHOTO); } catch (e) {}
    photo = '';
    root.style.removeProperty('--photo-bg');
    if (theme === 'photo') { theme = skin; lsSet(LS_THEME, theme); }
    apply(true);
  }

  // ---------- 面板 ----------
  var mask = null;
  function paintUI() {
    var cur = theme;
    var cards = document.querySelectorAll('.theme-card');
    for (var i = 0; i < cards.length; i++) {
      var on = cards[i].getAttribute('data-theme-id') === cur;
      cards[i].classList.toggle('on', on);
      cards[i].setAttribute('aria-pressed', on ? 'true' : 'false');
      if (cards[i].getAttribute('data-theme-id') === 'photo') cards[i].querySelector('.theme-prev').classList.toggle('has-photo', !!photo);
    }
    var chips = document.querySelectorAll('.theme-set-chip');
    for (var j = 0; j < chips.length; j++) chips[j].classList.toggle('cur', chips[j].getAttribute('data-theme-id') === cur);
    var acts = document.getElementById('theme-photo-actions');
    if (acts) acts.hidden = !photo;
    var pick = document.getElementById('theme-photo-change');
    if (pick) pick.hidden = !photo;
  }
  function openSheet() { if (!mask) return; mask.hidden = false; paintUI(); }
  function closeSheet() { if (mask) mask.hidden = true; }

  function catImgFor(id) {
    return id === 'cream' || id === 'photo' ? 'assets/face_kitten.webp' : 'assets/themes/face_' + id + '.webp';
  }

  function buildUI() {
    // 背景层
    var bg = document.createElement('div'); bg.id = 'theme-bg'; bg.setAttribute('aria-hidden', 'true');
    var ph = document.createElement('div'); ph.id = 'theme-photo'; ph.setAttribute('aria-hidden', 'true'); ph.innerHTML = '<i></i><b></b>';
    deco = document.createElement('div'); deco.id = 'theme-deco'; deco.setAttribute('aria-hidden', 'true');
    document.body.insertBefore(deco, document.body.firstChild);
    document.body.insertBefore(ph, document.body.firstChild);
    document.body.insertBefore(bg, document.body.firstChild);

    // 顶栏按钮
    var header = document.querySelector('.app-header');
    var btn = document.createElement('button');
    btn.type = 'button'; btn.className = 'theme-btn'; btn.id = 'theme-btn';
    btn.setAttribute('data-i18n-aria', 'theme_btn_aria'); btn.setAttribute('aria-label', T('theme_btn_aria'));
    btn.innerHTML = '<svg viewBox="0 0 32 32" aria-hidden="true"><path d="M16 3C8.3 3 3 8.4 3 15.2 3 22.6 9 29 16.2 29c2 0 3-1.2 2.6-2.8-.4-1.6.6-3 2.3-3H24c3 0 5-2.2 5-5.2C29 9.8 23.4 3 16 3z" fill="currentColor" opacity=".95"/><circle cx="10" cy="12" r="2.3" fill="#F48BB3"/><circle cx="16" cy="8.6" r="2.3" fill="#8FD0F7"/><circle cx="22" cy="12" r="2.3" fill="#9CCB78"/><circle cx="9.5" cy="19" r="2.3" fill="#E8B06E"/><circle cx="21.5" cy="19.5" r="2.6" fill="#fff" opacity=".9"/></svg>';
    header.appendChild(btn);
    btn.addEventListener('click', openSheet);

    // 面板
    mask = document.createElement('div');
    mask.className = 'theme-mask'; mask.id = 'theme-mask'; mask.hidden = true;
    var html = '<div class="theme-sheet" role="dialog" aria-modal="true" aria-labelledby="theme-sheet-title">' +
      '<div class="theme-sheet-head"><div class="theme-sheet-titles"><div class="theme-sheet-title" id="theme-sheet-title"><span aria-hidden="true">🎨</span><span data-i18n="theme_title"></span></div>' +
      '<div class="theme-sheet-sub" data-i18n="theme_sub"></div></div>' +
      '<button type="button" class="theme-close" id="theme-close" data-i18n-aria="theme_close" aria-label="×">×</button></div>' +
      '<div class="theme-grid">';
    ALL.forEach(function (id) {
      html += '<button type="button" class="theme-card" data-theme-id="' + id + '" aria-pressed="false">' +
        '<span class="theme-prev"><i class="tp-deco"></i>' +
        (id === 'photo' ? '<span class="theme-photo-icon" aria-hidden="true">🖼️</span>' : '<img class="tp-cat" alt="" src="' + catImgFor(id) + '">') +
        '<i class="tp-card"></i><i class="tp-btn"></i></span>' +
        '<span class="theme-name" data-i18n="theme_' + id + '"></span>' +
        '<span class="theme-mood" data-i18n="theme_' + id + '_mood"></span>' +
        '<span class="theme-check" aria-hidden="true">✓</span></button>';
    });
    html += '</div>' +
      '<div class="theme-photo-actions" id="theme-photo-actions" hidden>' +
      '<button type="button" id="theme-photo-change" data-i18n="theme_photo_change"></button>' +
      '<button type="button" id="theme-photo-remove" data-i18n="theme_photo_remove"></button></div>' +
      '<div class="theme-photo-note" data-i18n="theme_photo_note"></div>' +
      '<input type="file" accept="image/*" id="theme-photo-input" hidden>' +
      '</div>';
    mask.innerHTML = html;
    document.body.appendChild(mask);
    mask.addEventListener('click', function (ev) { if (ev.target === mask) closeSheet(); });
    document.getElementById('theme-close').addEventListener('click', closeSheet);
    mask.querySelector('.theme-grid').addEventListener('click', function (ev) {
      var card = ev.target.closest('.theme-card'); if (!card) return;
      var id = card.getAttribute('data-theme-id');
      if (id === 'photo' && photo && theme === 'photo') { pickPhoto(); return; }
      setTheme(id);
    });
    document.getElementById('theme-photo-change').addEventListener('click', pickPhoto);
    document.getElementById('theme-photo-remove').addEventListener('click', removePhoto);
    document.getElementById('theme-photo-input').addEventListener('change', function (ev) { handleFile(ev.target.files && ev.target.files[0]); });

    // 设置页入口（放在语言下面）
    var langNote = document.querySelector('#pw-settings-mask .lang-row');
    if (langNote) {
      var note = langNote.nextElementSibling;
      var row = document.createElement('button');
      row.type = 'button'; row.className = 'theme-set-row'; row.id = 'theme-set-row';
      var chips = ALL.map(function (id) { return '<span class="theme-set-chip" data-theme-id="' + id + '"></span>'; }).join('');
      row.innerHTML = '<span class="theme-set-label"><span aria-hidden="true">🎨 </span><span data-i18n="theme_title"></span></span><span class="theme-set-chips">' + chips + '<span aria-hidden="true">›</span></span>';
      (note && note.classList.contains('offwork-hint') ? note : langNote).insertAdjacentElement('afterend', row);
      row.addEventListener('click', openSheet);
    }
    if (window.I18N && window.I18N.apply) window.I18N.apply();
  }

  function start() {
    buildUI();
    apply(false);
    // 语言切换后，动态文字无需额外处理（全部走 data-i18n）
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', start); else start();
})();

