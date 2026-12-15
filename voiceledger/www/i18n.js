/* 多语言（中文 / 日本語 / English）· 核心
 * 词条放在 lang_zh.js / lang_ja.js / lang_en.js 里，用 I18N.add('zh', {...}) 注册；新增一种语言或一批词条只需要加文件/加 key。
 * 约定：
 *  - key 全小写下划线；占位符 {name}；数量单数形式可加 key + '_1'（只在 vars.n === 1 时用）
 *  - 缺词条时退回中文，再退回 key 本身（所以新功能可以先只写 zh）
 *  - HTML 里用 data-i18n / data-i18n-ph / data-i18n-aria / data-i18n-alt / data-i18n-title 标注，切换语言时 I18N.apply() 一次刷完
 *  - 账目里存的「分类」是语言无关的 key（food/transport/...），显示时用 I18N.catName(key)
 */
(function (global) {
  'use strict';
  var LS_LANG = 'voiceLedger.lang.v1';
  var LANGS = ['zh', 'ja', 'en'];
  var LOCALES = { zh: 'zh-CN', ja: 'ja-JP', en: 'en-US' };
  // Apple Vision 识别语言优先级：界面语言排第一
  var OCR_LANGS = { zh: ['zh-Hans', 'ja-JP', 'en-US'], ja: ['ja-JP', 'zh-Hans', 'en-US'], en: ['en-US', 'ja-JP', 'zh-Hans'] };
  var CAT_KEYS = ['food', 'transport', 'shopping', 'water', 'electricity', 'internet', 'gas', 'phone', 'entertainment', 'medical', 'other'];
  // 旧版本把中文名直接存进账目 / 预算里，读取时迁移成 key
  var LEGACY_ZH = { '吃饭': 'food', '交通': 'transport', '购物': 'shopping', '水费': 'water', '电费': 'electricity', '网费': 'internet', '煤气费': 'gas', '电话费': 'phone', '娱乐': 'entertainment', '医疗': 'medical', '其他': 'other' };

  var dict = {};
  var cur = 'zh';

  function add(lang, obj) {
    dict[lang] = dict[lang] || {};
    for (var k in obj) if (Object.prototype.hasOwnProperty.call(obj, k)) dict[lang][k] = obj[k];
  }
  function normalize(code) {
    var s = String(code || '').toLowerCase();
    if (s.indexOf('zh') === 0) return 'zh';
    if (s.indexOf('ja') === 0) return 'ja';
    if (s.indexOf('en') === 0) return 'en';
    return null;
  }
  function detect(storage, nav) {
    try {
      var saved = storage && storage.getItem(LS_LANG);
      if (saved && LANGS.indexOf(saved) >= 0) return saved;
    } catch (e) {}
    var list = [];
    if (nav) { if (nav.languages && nav.languages.length) list = list.concat([].slice.call(nav.languages)); if (nav.language) list.push(nav.language); }
    for (var i = 0; i < list.length; i++) { var l = normalize(list[i]); if (l) return l; }
    return 'zh';
  }
  function raw(key) {
    var d = dict[cur] || {};
    var v = d[key];
    if (v == null) v = (dict.zh || {})[key];
    return v;
  }
  function t(key, vars) {
    var d = dict[cur] || {};
    var s = raw(key);
    if (s == null) return key;
    if (typeof s !== 'string') return s;
    if (vars && vars.n === 1 && d[key + '_1'] != null) s = d[key + '_1'];
    return s.replace(/\{(\w+)\}/g, function (m, k) { return vars && vars[k] != null ? vars[k] : m; });
  }
  function list(key) { var v = raw(key); return Array.isArray(v) ? v : []; }
  function catName(key) {
    if (!key) return t('cat_other');
    if (LEGACY_ZH[key]) key = LEGACY_ZH[key];
    var k = 'cat_' + key;
    var v = raw(k);
    return v == null ? String(key) : t(k);
  }
  function catKey(v) { return LEGACY_ZH[v] || v; }

  function apply(root) {
    root = root || (typeof document !== 'undefined' ? document : null);
    if (!root) return;
    var q = function (sel, fn) { [].forEach.call(root.querySelectorAll(sel), fn); };
    q('[data-i18n]', function (el) { el.textContent = t(el.getAttribute('data-i18n')); });
    q('[data-i18n-ph]', function (el) { el.setAttribute('placeholder', t(el.getAttribute('data-i18n-ph'))); });
    q('[data-i18n-aria]', function (el) { el.setAttribute('aria-label', t(el.getAttribute('data-i18n-aria'))); });
    q('[data-i18n-alt]', function (el) { el.setAttribute('alt', t(el.getAttribute('data-i18n-alt'))); });
    q('[data-i18n-title]', function (el) { el.setAttribute('title', t(el.getAttribute('data-i18n-title'))); });
    if (typeof document !== 'undefined') {
      document.title = t('app_title');
      document.documentElement.setAttribute('lang', cur === 'zh' ? 'zh-CN' : cur === 'ja' ? 'ja' : 'en');
      document.documentElement.setAttribute('data-lang', cur);
      // CSS 里的猫猫文案（空列表提示）走自定义属性
      document.documentElement.style.setProperty('--empty-hint', JSON.stringify(t('empty_hint')));
    }
  }
  function set(lang, storage) {
    if (LANGS.indexOf(lang) < 0) lang = 'zh';
    cur = lang;
    try { (storage || (typeof localStorage !== 'undefined' ? localStorage : null)).setItem(LS_LANG, lang); } catch (e) {}
    apply();
    return cur;
  }
  function init(storage, nav) {
    cur = detect(storage || (typeof localStorage !== 'undefined' ? localStorage : null), nav || (typeof navigator !== 'undefined' ? navigator : null));
    apply();
    return cur;
  }

  var api = {
    LANGS: LANGS, CAT_KEYS: CAT_KEYS, LEGACY_ZH: LEGACY_ZH, LS_LANG: LS_LANG,
    add: add, t: t, list: list, catName: catName, catKey: catKey, apply: apply, set: set, init: init, detect: detect, normalize: normalize,
    get lang() { return cur; },
    get locale() { return LOCALES[cur]; },
    get speechLocale() { return LOCALES[cur]; },
    get ocrLanguages() { return OCR_LANGS[cur].slice(); },
    _dict: dict, _use: function (l) { cur = l; }
  };
  global.I18N = api;
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
})(typeof window !== 'undefined' ? window : globalThis);
