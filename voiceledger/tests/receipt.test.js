'use strict';
const { parseReceipt } = require('../www/receipt_parser.js');
const TODAY = '2026-12-03';

// 真实风格的日本小票 OCR 文本（含 お預り/お釣り/小計/税額/ポイント 等陷阱）
const S = {};

S.seven = `セブン-イレブン 新宿三丁目店
東京都新宿区新宿3-1-1
TEL 03-1234-5678
2026年12月02日(水) 12:34 レジ#03
おにぎり 鮭            ¥150
お茶 500ml            ¥140
ミックスサンド         ¥298
小計                   ¥588
(内消費税等 8%         ¥43)
合計                   ¥588
お預り                ¥1,000
お釣り                 ¥412
現金                  ¥1,000
nanacoポイント 3pt
登録番号 T1234567890123`;

S.lawsonSplit = `ローソン 渋谷道玄坂店
2026/12/01 08:15
レジ 02
サンドイッチ ¥258
コーヒーM ¥150
小計 ¥408
消費税 ¥32
合計
¥408
クレジット ¥408
VISA`;

S.familymart = `ファミリーマート 池袋西口店
2026-11-30 21:05
お弁当 ¥498
唐揚げ ¥180
お買上げ点数 2点
合計 ¥678
お預り ¥1,000
お釣り ¥322
現金`;

S.aeon = `イオン 幕張新都心店
2026年12月01日 18:22
レジ: 12
鶏もも肉 ¥398
牛乳 ¥218
食パン ¥148
バナナ ¥198
小計 ¥962
外税 8% ¥77
お買上げ合計 ¥1,039
(税率8%対象 ¥962)
お預り ¥2,000
お釣り ¥961
WAON ポイント 10P`;

S.supermarketFull = `スーパーライフ 中野店
令和8年12月2日 19:40
大根 ¥128
豚バラ ¥498
卵 ¥258
お買上点数 3点
小計 ¥884
税額 ¥70
合計 ¥954
クレジット ¥954
ポイント残高 1,204pt`;

S.drug = `マツモトキヨシ 渋谷センター街店
2026年12月3日 15:02
シャンプー ¥798
歯みがき粉 ¥258
ティッシュ ¥198
小計 ¥1,254
消費税(10%) ¥125
合計 ¥1,379
PayPay ¥1,379
ポイント利用 0
今回付与ポイント 13`;

S.drugFullWidth = `ツルハドラッグ 札幌駅前店
２０２６年１１月２８日
風邪薬 　　 ￥１,２８０
マスク 　　 ￥４９８
小計　￥１,７７８
合計　￥１,９５６
お預り　￥２,０００
お釣　￥４４`;

S.daiso = `ダイソー 池袋店
2026/11/29 13:10
収納ケース 110円×3
小計 330円
合計 363円
(内消費税 33円)
お預り 500円
お釣り 137円`;

S.donki = `ドン・キホーテ 新宿東口店
2026/12/02 23:11
お菓子 ¥1,280
飲料 ¥980
合計 ¥2,260
税込合計 ¥2,486
クレジット
VISA
お支払金額 ¥2,486`;

S.ramen = `ラーメン一蘭 新宿中央東口店
2026年12月2日 20:15
ラーメン 1 ¥1,090
替玉 ¥210
合計 ¥1,300
お預り ¥1,500
お釣り ¥200`;

S.izakaya = `居酒屋 とりよし 新橋店
2026/11/27 21:48
テーブル 12
お通し 2 ¥600
生ビール 4 ¥2,200
焼き鳥盛り合わせ ¥1,480
小計 ¥4,280
サービス料 10% ¥428
お会計 ¥4,708
クレジット ¥4,708`;

S.lunch = `レストラン さくら
2026年12月3日 12:20
日替わりランチ ¥980
ドリンク ¥150
合計(税込) ¥1,130
お預り ¥2,000
お釣り ¥870
現金`;

S.cafe = `スターバックス コーヒー 渋谷店
2026/12/01 10:05
ドリップコーヒー Tall ¥350
合計 ¥350
Suica ¥350
残高 ¥2,310`;

S.yoshinoya = `吉野家 秋葉原店
2026/11/30 19:00
牛丼 並 ¥468
味噌汁 ¥110
小計 ¥578
消費税 ¥46
お会計 ¥624
お預り ¥1,000
お釣り ¥376`;

S.sushi = `回転寿司 すし政
2026年11月29日 18:30
お会計 ¥3,850
(内消費税 ¥350)
お支払い クレジットカード`;

S.taxi = `タクシー領収書
東京無線タクシー
2026年12月02日 23:42
乗車 新宿 → 目黒
運賃 ¥3,450
深夜割増 ¥690
合計 ¥4,140
現金`;

S.taxiPlain = `〇〇交通 領収証
2026/11/30 07:51
領収金額 ¥1,820
乗車地 渋谷
降車地 品川
タクシー`;

S.jr = `JR東日本
乗車券 新宿→東京
2026年12月1日
運賃 ¥210
ICカード Suica
残額 ¥1,540`;

S.shinkansen = `JR東海 東海道新幹線
のぞみ 新大阪→東京 指定席
2026年11月28日
ご請求額 ¥14,720
クレジットカード`;

S.parking = `タイムズ 新宿駅前
2026/12/03 11:00
駐車料金 ¥1,200
お預り ¥2,000
お釣り ¥800
現金`;

S.gas = `ENEOS セルフ 環八店
2026年12月1日
レギュラー 25.31L
給油量 25.31L
単価 ¥168
合計 ¥4,252
クレジット`;

S.clinic = `さくらクリニック
2026年12月2日
診療費 ¥1,980
調剤 ¥620
合計 ¥2,600
現金 ¥3,000
お釣 ¥400`;

S.cinema = `TOHOシネマズ 新宿
2026/12/02 19:00
映画 一般 ¥1,900
合計 ¥1,900
クレジット ¥1,900`;

S.karaoke = `カラオケ館 渋谷本店
2026/11/28 22:30
室料 ¥2,400
ドリンク ¥600
お会計 ¥3,000
現金`;

S.chinese = `中餐馆 福满楼
2026-12-01 19:30
麻婆豆腐 ¥880
炒饭 ¥780
合计 ¥1,660
现金 ¥2,000
找零 ¥340`;

S.noKeywordYen = `○○商店
2026/12/03
お買い物ありがとう
¥ 1,500`;

S.noAmount = `商店名
2026/12/03
ありがとうございました`;

S.splitTotal = `ミニストップ 恵比寿店
2026/12/03 09:12
ソフトクリーム ¥280
合計
¥280
お預り
¥500
お釣り
¥220`;

S.taxTable = `ヨドバシカメラ マルチメディア梅田
2026年12月01日
USBケーブル ¥1,480
小計 ¥1,480
10%対象 ¥1,480
消費税 ¥134
お買上げ ¥1,480
ポイント 148pt
クレジット ¥1,480`;

S.lawsonOcrNoise = `ローソン 銀座一丁目店
12月3日 07:45
おにぎり ¥140
合計 ¥140
nanaco ¥140`;

S.foodcourtLunchPack = `ローソン 新橋駅前店
2026/12/03 12:00
ランチパック ¥198
お茶 ¥140
合計 ¥338
お預り ¥500
お釣り ¥162`;

S.bigTotalAfterPoints = `西友 川崎店
2026/12/02 17:45
商品A ¥2,000
商品B ¥1,500
小計 ¥3,500
値引 -¥200
ポイント値引 -¥100
合計 ¥3,200
クレジット ¥3,200`;

S.spaced = `ファミリーマート 東京駅八重洲店
2026/12/03 06:50
サンドイッチ ¥320
小 計 ¥320
合 計 ¥320
お 預 り ¥1,000
お 釣 り ¥680`;

S.english = `FamilyMart Shibuya
2026/12/03 22:10
Onigiri 150
Water 110
SUBTOTAL 260
TAX 20
TOTAL ¥280
CASH 500
CHANGE 220`;

S.fwTotal = `スーパーマルエツ 川口店
２０２６年１２月０２日
お会計　￥１,２３４
お預り　￥１,５００
お釣り　￥２６６`;

// [name, 期望]
const cases = [
  ['seven', { amount: 588, category: '购物', date: '2026-12-02', payment: 'cash', store: 'セブン-イレブン 新宿三丁目店' }],
  ['lawsonSplit', { amount: 408, category: '购物', date: '2026-12-01', payment: 'mobile' }],
  ['familymart', { amount: 678, category: '购物', date: '2026-11-30', payment: 'cash' }],
  ['aeon', { amount: 1039, category: '购物', date: '2026-12-01' }],
  ['supermarketFull', { amount: 954, category: '购物', date: '2026-12-02', payment: 'mobile' }],
  ['drug', { amount: 1379, category: '购物', date: '2026-12-03', payment: 'mobile' }],
  ['drugFullWidth', { amount: 1956, category: '购物', date: '2026-11-28', payment: 'cash' }],
  ['daiso', { amount: 363, category: '购物', payment: 'cash' }],
  ['donki', { amount: 2486, category: '购物', payment: 'mobile' }],
  ['ramen', { amount: 1300, category: '吃饭', date: '2026-12-02', payment: 'cash' }],
  ['izakaya', { amount: 4708, category: '吃饭', date: '2026-11-27', payment: 'mobile' }],
  ['lunch', { amount: 1130, category: '吃饭', payment: 'cash' }],
  ['cafe', { amount: 350, category: '吃饭', payment: 'mobile' }],
  ['yoshinoya', { amount: 624, category: '吃饭', payment: 'cash' }],
  ['sushi', { amount: 3850, category: '吃饭', date: '2026-11-29', payment: 'mobile' }],
  ['taxi', { amount: 4140, category: '交通', date: '2026-12-02', payment: 'cash' }],
  ['taxiPlain', { amount: 1820, category: '交通', date: '2026-11-30' }],
  ['jr', { amount: 210, category: '交通', date: '2026-12-01', payment: 'mobile' }],
  ['shinkansen', { amount: 14720, category: '交通', date: '2026-11-28', payment: 'mobile' }],
  ['parking', { amount: 1200, category: '交通', payment: 'cash' }],
  ['gas', { amount: 4252, category: '交通', payment: 'mobile' }],
  ['clinic', { amount: 2600, category: '医疗', date: '2026-12-02', payment: 'cash' }],
  ['cinema', { amount: 1900, category: '娱乐', payment: 'mobile' }],
  ['karaoke', { amount: 3000, category: '娱乐', payment: 'cash' }],
  ['chinese', { amount: 1660, category: '吃饭', payment: 'cash' }],
  ['noKeywordYen', { amount: 1500, category: '购物', date: '2026-12-03' }],
  ['noAmount', { amount: null, category: '购物', date: '2026-12-03' }],
  ['splitTotal', { amount: 280, category: '购物', date: '2026-12-03', payment: 'cash' }],
  ['taxTable', { amount: 1480, category: '购物', date: '2026-12-01', payment: 'mobile' }],
  ['lawsonOcrNoise', { amount: 140, category: '购物', date: '2026-12-03', payment: 'mobile' }],
  ['foodcourtLunchPack', { amount: 338, category: '购物', payment: 'cash' }],
  ['spaced', { amount: 320, category: '购物', payment: 'cash' }],
  ['english', { amount: 280, category: '购物', payment: 'cash' }],
  ['fwTotal', { amount: 1234, category: '购物', date: '2026-12-02', payment: 'cash' }],
  ['bigTotalAfterPoints', { amount: 3200, category: '购物', payment: 'mobile' }]
];

let fail = 0;
for (const [name, expect] of cases) {
  const r = parseReceipt(S[name], TODAY);
  const bad = [];
  for (const [k, v] of Object.entries(expect)) {
    if (r[k] !== v) bad.push(`${k}: 期望 ${JSON.stringify(v)}，实际 ${JSON.stringify(r[k])}`);
  }
  if (bad.length) { fail++; console.log(`✗ ${name}\n    ${bad.join('\n    ')}\n    完整结果 ${JSON.stringify(r)}`); }
  else console.log(`✓ ${name} → ¥${r.amount} ${r.category} ${r.date} ${r.payment} 「${r.store}」`);
}
console.log(fail === 0 ? `\n全部 ${cases.length} 张小票通过` : `\n${fail} 张失败（共 ${cases.length}）`);
process.exit(fail ? 1 : 0);
