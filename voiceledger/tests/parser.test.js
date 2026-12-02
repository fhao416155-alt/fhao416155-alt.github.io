'use strict';
const { parseExpense } = require('../www/parser.js');
const TODAY = '2026-12-02'; // 周三

const cases = [
  // 任务指定的 5 句
  { text: '买东西500', expect: { amount: 500, category: '购物', date: '2026-12-02' } },
  { text: '11月份电费五百', expect: { amount: 500, category: '电费', date: '2026-11-30' } },
  { text: '昨天打车去机场花了八百六十，现金付的', expect: { amount: 860, category: '交通', date: '2026-12-01', payment: 'cash', note: '打车去机场' } },
  { text: '花了五百', expect: { amount: 500, category: '其他', date: '2026-12-02' } },
  { text: '买洗衣液五百', expect: { amount: 500, category: '购物', date: '2026-12-02' } },
  // 追加覆盖
  { text: '午饭花了六百八', expect: { amount: 680, category: '吃饭', note: '午饭' } },
  { text: '11月份话费是3000', expect: { amount: 3000, category: '电话费', date: '2026-11-30' } },
  { text: '上个月话费三千', expect: { amount: 3000, category: '电话费', date: '2026-11-30' } },
  { text: '11月15号电费五百', expect: { amount: 500, category: '电费', date: '2026-11-15' } },
  { text: '电费八千五', expect: { amount: 8500, category: '电费' } },
  { text: '买纸巾三百，扫码付的', expect: { amount: 300, category: '购物', payment: 'mobile' } },
  { text: '水费两千', expect: { amount: 2000, category: '水费' } },
  { text: '煤气费四千五', expect: { amount: 4500, category: '煤气费' } },
  { text: '网费五千', expect: { amount: 5000, category: '网费' } },
  { text: '看电影一千二', expect: { amount: 1200, category: '娱乐' } },
  { text: '去医院买药八百', expect: { amount: 800, category: '医疗' } },
];

let fail = 0;
for (const c of cases) {
  const r = parseExpense(c.text, TODAY);
  const bad = [];
  for (const [k, v] of Object.entries(c.expect)) {
    if (r[k] !== v) bad.push(`${k}: 期望 ${JSON.stringify(v)}，实际 ${JSON.stringify(r[k])}`);
  }
  if (bad.length) { fail++; console.log(`✗ 「${c.text}」\n    ${bad.join('\n    ')}\n    完整结果 ${JSON.stringify(r)}`); }
  else console.log(`✓ 「${c.text}」→ ${JSON.stringify(r)}`);
}
console.log(fail === 0 ? `\n全部 ${cases.length} 句通过` : `\n${fail} 句失败`);
process.exit(fail ? 1 : 0);
