'use strict';
// 日本語 / English 的语音·文字记账解析测试（中文 76 句在 parser.test.js）
const { parseExpense } = require('../www/parser.js');
const TODAY = '2026-12-02'; // 周三

const ja = [
  { text: '昼ご飯 800円', expect: { amount: 800, category: 'food' } },
  { text: 'ランチに1000円使った', expect: { amount: 1000, category: 'food', note: 'ランチ' } },
  { text: '昨日タクシー代 3500円', expect: { amount: 3500, category: 'transport', date: '2026-12-01', note: 'タクシー代' } },
  { text: '一昨日 ラーメン 900円', expect: { amount: 900, category: 'food', date: '2026-11-30' } },
  { text: '電気代 8500円', expect: { amount: 8500, category: 'electricity' } },
  { text: '11月分の電気代 8500円', expect: { amount: 8500, category: 'electricity', date: '2026-11-30' } },
  { text: '11月15日 水道代 4200円', expect: { amount: 4200, category: 'water', date: '2026-11-15' } },
  { text: 'ガス代 4500円', expect: { amount: 4500, category: 'gas' } },
  { text: 'ネット代 5千円', expect: { amount: 5000, category: 'internet' } },
  { text: '先月の携帯代 7千円', expect: { amount: 7000, category: 'phone', date: '2026-11-30' } },
  { text: '電話代 3000円', expect: { amount: 3000, category: 'phone' } },
  { text: '病院 3000円', expect: { amount: 3000, category: 'medical' } },
  { text: '薬局で薬 600円', expect: { amount: 600, category: 'medical' } },
  { text: '歯医者 4500円', expect: { amount: 4500, category: 'medical' } },
  { text: '映画 1900円', expect: { amount: 1900, category: 'entertainment' } },
  { text: 'カラオケ 2500円', expect: { amount: 2500, category: 'entertainment' } },
  { text: 'スーパーで買い物 3200円', expect: { amount: 3200, category: 'shopping' } },
  { text: 'コンビニ 480円', expect: { amount: 480, category: 'shopping' } },
  { text: 'ユニクロ 1万2千円', expect: { amount: 12000, category: 'shopping' } },
  { text: 'Suicaチャージ 3000円', expect: { amount: 3000, category: 'transport' } },
  { text: '電車代 1,200円', expect: { amount: 1200, category: 'transport' } },
  { text: 'ガソリン代 5500円', expect: { amount: 5500, category: 'transport' } },
  { text: '千円', expect: { amount: 1000, category: 'other' } },
  { text: '3万5千円 家賃', expect: { amount: 35000, category: 'other' } },
  { text: '二千五百円 カフェ', expect: { amount: 2500, category: 'food' } },
  { text: '１２００円 弁当', expect: { amount: 1200, category: 'food' } },
  { text: 'スタバ ¥650', expect: { amount: 650, category: 'food' } },
  { text: '居酒屋 6000円 現金払い', expect: { amount: 6000, category: 'food' } },
  { text: 'パンツ 1980円', expect: { amount: 1980, category: 'shopping' } },
  { text: '今日 バス 230円', expect: { amount: 230, category: 'transport', date: '2026-12-02' } },
  { text: '3月分の電気代 6200円', expect: { amount: 6200, category: 'electricity', date: '2026-03-31' } },
  { text: '1.5万円 旅行', expect: { amount: 15000, category: 'entertainment' } },
  { text: '買った 本 1500円', expect: { amount: 1500, category: 'shopping' } },
  { text: '二人でランチ 3000円', expect: { amount: 3000, category: 'food' } },
];

const en = [
  { text: 'lunch 800 yen', expect: { amount: 800, category: 'food', note: 'lunch' } },
  { text: 'taxi 3500', expect: { amount: 3500, category: 'transport' } },
  { text: 'spent $12.50 on coffee', expect: { amount: 12.5, category: 'food', note: 'coffee' } },
  { text: 'yesterday dinner 2400 yen', expect: { amount: 2400, category: 'food', date: '2026-12-01' } },
  { text: 'the day before yesterday ramen 900', expect: { amount: 900, category: 'food', date: '2026-11-30' } },
  { text: 'electricity bill 8500', expect: { amount: 8500, category: 'electricity' } },
  { text: 'November electricity 8,500 yen', expect: { amount: 8500, category: 'electricity', date: '2026-11-30' } },
  { text: 'Nov 15 water bill 4200', expect: { amount: 4200, category: 'water', date: '2026-11-15' } },
  { text: '15th of November gas bill 4500', expect: { amount: 4500, category: 'gas', date: '2026-11-15' } },
  { text: 'internet 5k', expect: { amount: 5000, category: 'internet' } },
  { text: 'last month phone bill 7000', expect: { amount: 7000, category: 'phone', date: '2026-11-30' } },
  { text: 'doctor 3000', expect: { amount: 3000, category: 'medical' } },
  { text: 'pharmacy medicine 600 yen', expect: { amount: 600, category: 'medical' } },
  { text: 'dentist 4500', expect: { amount: 4500, category: 'medical' } },
  { text: 'movie 1900', expect: { amount: 1900, category: 'entertainment' } },
  { text: 'karaoke with friends 2500', expect: { amount: 2500, category: 'entertainment' } },
  { text: 'groceries 3200', expect: { amount: 3200, category: 'shopping' } },
  { text: 'convenience store 480 yen', expect: { amount: 480, category: 'shopping' } },
  { text: 'bought shoes 1.2k', expect: { amount: 1200, category: 'shopping' } },
  { text: 'train fare 1,200', expect: { amount: 1200, category: 'transport' } },
  { text: 'bought lunch 900', expect: { amount: 900, category: 'food' } },
  { text: 'five hundred yen coffee', expect: { amount: 500, category: 'food' } },
  { text: 'taxi twelve hundred', expect: { amount: 1200, category: 'transport' } },
  { text: 'two thousand five hundred groceries', expect: { amount: 2500, category: 'shopping' } },
  { text: 'a thousand yen snack', expect: { amount: 1000, category: 'food' } },
  { text: '¥650 starbucks', expect: { amount: 650, category: 'food' } },
  { text: 'dinner 6000 paid in cash', expect: { amount: 6000, category: 'food', note: 'dinner' } },
  { text: 'bus 230 yen today', expect: { amount: 230, category: 'transport', date: '2026-12-02' } },
  { text: 'parking 800', expect: { amount: 800, category: 'transport' } },
  { text: 'rent 3万5千円', expect: { amount: 35000, category: 'other' } },
  { text: 'gasoline 5500', expect: { amount: 5500, category: 'transport' } },
  { text: 'bought something 700', expect: { amount: 700, category: 'shopping' } },
  { text: 'haircut 4000', expect: { amount: 4000, category: 'other' } },
  { text: 'Mar 3 electricity 6200', expect: { amount: 6200, category: 'electricity', date: '2026-03-03' } },
];

let fail = 0;
function run(label, cases) {
  let ok = 0;
  for (const c of cases) {
    const r = parseExpense(c.text, TODAY);
    const bad = [];
    for (const [k, v] of Object.entries(c.expect)) if (r[k] !== v) bad.push(`${k}: 期望 ${JSON.stringify(v)}，实际 ${JSON.stringify(r[k])}`);
    if (r.payment !== '') bad.push('payment 应为空');
    if (bad.length) { fail++; console.log(`✗ [${label}] 「${c.text}」\n    ${bad.join('\n    ')}\n    完整结果 ${JSON.stringify(r)}`); }
    else { ok++; console.log(`✓ [${label}] 「${c.text}」→ ¥${r.amount} ${r.category} ${r.date} 「${r.note}」`); }
  }
  console.log(`${label}: ${ok}/${cases.length}`);
}
run('ja', ja);
run('en', en);
console.log(fail === 0 ? `\n全部 ${ja.length + en.length} 句通过（ja ${ja.length} + en ${en.length}）` : `\n${fail} 句失败`);
process.exit(fail ? 1 : 0);
