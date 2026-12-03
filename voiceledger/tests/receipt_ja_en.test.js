'use strict';
// 新增：更多日本語小票 + English 小票（原 35 张在 receipt.test.js）
const { parseReceipt } = require('../www/receipt_parser.js');
const TODAY = '2026-12-03';
const S = {};

S.ja_izakaya = `居酒屋 だるま 渋谷店
2026/12/01 21:40
生ビール x3     1,650
唐揚げ          680
お通し          400
小計          2,730
消費税(10%)      273
合計          ¥3,003
お預り        ¥5,000
お釣り        ¥1,997`;

S.ja_drug = `マツモトキヨシ 池袋東口店
令和8年12月2日 18:05
ティッシュ 5箱    398
シャンプー       698
小計 1,096
(内消費税等 8%) 81
お買上げ合計  ¥1,096 税込
ポイント 10pt`;

S.ja_taxi = `東京無線タクシー
領収書
2026年12月02日
運賃  ¥2,480
ご請求額 ¥2,480`;

S.ja_clinic = `さくら内科クリニック
診察日 2026年11月30日
初診料 288点
窓口負担額 ¥3,200
お預り ¥5,000
お釣り ¥1,800`;

S.en_cafe = `BLUE BOTTLE COFFEE
Shibuya
Dec 2, 2026  10:15 AM
Latte x2          1,300
Cake                650
SUBTOTAL          1,950
TAX                 156
TOTAL            ¥2,106
CASH              2,500
CHANGE              394
Thank you!`;

S.en_super = `FRESH MARKET Aoyama
03 Dec 2026
Milk              198
Bread             248
Items: 2
TOTAL INCL. TAX   ¥476
VISA ending 4242`;

S.en_dollar = `Joe's Burger Kitchen
12/01/2026
Cheeseburger     $9.50
Fries            $3.50
Sub Total       $13.00
Sales Tax        $1.04
Tip              $2.00
TOTAL           $16.04`;

S.en_taxi = `City Taxi Co.
Receipt
2026-12-02
Fare            2,350 yen
TOTAL           2,350 yen
Paid by card`;

S.en_hospital = `Sakura General Hospital
Date: 2 December 2026
Consultation fee   3,800
Prescription         900
Total Amount Due  ¥4,700`;

S.en_convenience = `LAWSON  Convenience Store
12/02/2026 07:55
Onigiri            140
Coffee             110
TOTAL              250
Tendered         1,000
Change             750`;

const cases = [
  ['ja_izakaya', { amount: 3003, category: 'food', date: '2026-12-01' }],
  ['ja_drug', { amount: 1096, category: 'shopping', date: '2026-12-02' }],
  ['ja_taxi', { amount: 2480, category: 'transport', date: '2026-12-02' }],
  ['ja_clinic', { amount: 3200, category: 'medical', date: '2026-11-30' }],
  ['en_cafe', { amount: 2106, category: 'food', date: '2026-12-02' }],
  ['en_super', { amount: 476, category: 'shopping', date: '2026-12-03' }],
  ['en_dollar', { amount: 16, category: 'food', date: '2026-12-01' }],
  ['en_taxi', { amount: 2350, category: 'transport', date: '2026-12-02' }],
  ['en_hospital', { amount: 4700, category: 'medical', date: '2026-12-02' }],
  ['en_convenience', { amount: 250, category: 'shopping', date: '2026-12-02' }],
];
let fail = 0;
for (const [name, expect] of cases) {
  const r = parseReceipt(S[name], TODAY);
  const bad = [];
  for (const [k, v] of Object.entries(expect)) if (r[k] !== v) bad.push(`${k}: 期望 ${JSON.stringify(v)}，实际 ${JSON.stringify(r[k])}`);
  if (bad.length) { fail++; console.log(`✗ ${name}\n    ${bad.join('\n    ')}\n    ${JSON.stringify(r)}`); }
  else console.log(`✓ ${name} → ¥${r.amount} ${r.category} ${r.date} 「${r.store}」`);
}
console.log(fail === 0 ? `\n全部 ${cases.length} 张 ja/en 小票通过` : `\n${fail} 张失败（共 ${cases.length}）`);
process.exit(fail ? 1 : 0);
