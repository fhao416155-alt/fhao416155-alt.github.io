'use strict';
// 多语言词条检查：三种语言 key 完全一致、占位符一致、分类名齐全、没有空串
const I = require('../www/i18n.js');
global.I18N = I;
require('../www/lang_zh.js'); require('../www/lang_ja.js'); require('../www/lang_en.js');
const d = I._dict;
let fail = 0;
const bad = (m) => { fail++; console.log('✗ ' + m); };
const keys = (l) => Object.keys(d[l]).filter((k) => !/_1$/.test(k) || d.zh[k] !== undefined).sort();
const zhKeys = Object.keys(d.zh).filter((k) => !/_1$/.test(k)).sort();
for (const l of ['ja', 'en']) {
  const ks = Object.keys(d[l]).filter((k) => !/_1$/.test(k)).sort();
  const missing = zhKeys.filter((k) => !(k in d[l])), extra = ks.filter((k) => !(k in d.zh));
  if (missing.length) bad(l + ' 缺词条：' + missing.join(','));
  if (extra.length) bad(l + ' 多余词条（zh 里没有）：' + extra.join(','));
  else if (!missing.length) console.log('✓ ' + l + ' 词条与 zh 完全一致（' + ks.length + ' 条）');
}
const ph = (s) => (typeof s === 'string' ? (s.match(/\{\w+\}/g) || []).sort().join('') : '');
for (const l of ['ja', 'en']) {
  let n = 0;
  for (const k of zhKeys) {
    if (!(k in d[l])) continue;
    const a = d.zh[k], b = d[l][k];
    if (typeof a !== typeof b || Array.isArray(a) !== Array.isArray(b)) { bad(l + ' ' + k + ' 类型不同'); continue; }
    if (Array.isArray(a)) { if (a.length !== b.length) bad(l + ' ' + k + ' 数组长度不同'); continue; }
    if (b === '' && a !== '') bad(l + ' ' + k + ' 为空');
    // 月份名占位符 mon 与 m 互换允许
    const norm = (s) => ph(s).replace(/\{mon\}/g, '{m}');
    if (norm(a) !== norm(b)) bad(l + ' ' + k + ' 占位符不一致：zh ' + ph(a) + ' / ' + l + ' ' + ph(b));
    else n++;
  }
  if (!fail) console.log('✓ ' + l + ' 占位符一致（' + n + ' 条检查）');
}
for (const l of ['zh', 'ja', 'en']) {
  I._use(l);
  const names = I.CAT_KEYS.map((c) => I.catName(c));
  if (names.some((x) => !x || /^cat_/.test(x)) || new Set(names).size !== 11) bad(l + ' 分类名不全或重复：' + names.join('/'));
  else console.log('✓ ' + l + ' 11 个分类名：' + names.join(' / '));
  if (I.list('weekday_short').length !== 7 || I.list('months_short').length !== 12) bad(l + ' 星期/月份数组长度不对');
}
I._use('zh');
// 旧版中文分类名 → key
for (const [zh, key] of Object.entries(I.LEGACY_ZH)) if (I.catKey(zh) !== key) bad('迁移映射不对 ' + zh);
if (!fail) console.log('✓ 旧中文分类名 → key 迁移映射 ' + Object.keys(I.LEGACY_ZH).length + ' 个');
// 语言探测
const det = (langs, saved) => I.detect({ getItem: () => saved || null }, { languages: langs, language: langs[0] });
const cases = [[['ja-JP'], null, 'ja'], [['en-US'], null, 'en'], [['zh-Hans-CN'], null, 'zh'], [['fr-FR'], null, 'zh'], [['fr-FR', 'ja'], null, 'ja'], [['en-US'], 'ja', 'ja']];
for (const [l, s, want] of cases) if (det(l, s) !== want) bad('detect ' + l + ' saved=' + s + ' 期望 ' + want + ' 实际 ' + det(l, s)); 
if (!fail) console.log('✓ 语言探测 ' + cases.length + ' 个用例（含已保存优先、未知语言退回中文）');
I._use('ja'); const loc = [I.speechLocale]; I._use('en'); loc.push(I.speechLocale); I._use('zh'); loc.push(I.speechLocale);
if (loc.join() !== 'ja-JP,en-US,zh-CN') bad('语音语言 ' + loc); else console.log('✓ 语音识别语言 ja-JP / en-US / zh-CN');
console.log(fail ? '\n' + fail + ' 项失败' : '\n全部 i18n 检查通过');
process.exit(fail ? 1 : 0);
