'use strict';
const { parseExpense, ZH_TO_KEY } = require('../www/parser.js');
const TODAY = '2026-12-02'; // 周三

const cases = [
  // 任务指定的 5 句（原 16 句，必须继续通过）
  { text: '买东西500', expect: { amount: 500, category: '购物', date: '2026-12-02' } },
  { text: '11月份电费五百', expect: { amount: 500, category: '电费', date: '2026-11-30' } },
  { text: '昨天打车去机场花了八百六十，现金付的', expect: { amount: 860, category: '交通', date: '2026-12-01', note: '打车去机场' } },
  { text: '花了五百', expect: { amount: 500, category: '其他', date: '2026-12-02' } },
  { text: '买洗衣液五百', expect: { amount: 500, category: '购物', date: '2026-12-02' } },
  { text: '午饭花了六百八', expect: { amount: 680, category: '吃饭', note: '午饭' } },
  { text: '11月份话费是3000', expect: { amount: 3000, category: '电话费', date: '2026-11-30' } },
  { text: '上个月话费三千', expect: { amount: 3000, category: '电话费', date: '2026-11-30' } },
  { text: '11月15号电费五百', expect: { amount: 500, category: '电费', date: '2026-11-15' } },
  { text: '电费八千五', expect: { amount: 8500, category: '电费' } },
  { text: '买纸巾三百，扫码付的', expect: { amount: 300, category: '购物' } },
  { text: '水费两千', expect: { amount: 2000, category: '水费' } },
  { text: '煤气费四千五', expect: { amount: 4500, category: '煤气费' } },
  { text: '网费五千', expect: { amount: 5000, category: '网费' } },
  { text: '看电影一千二', expect: { amount: 1200, category: '娱乐' } },
  { text: '去医院买药八百', expect: { amount: 800, category: '医疗' } },

  // —— 浩说的「坐车 500」及带单位/付款的说法 ——
  { text: '坐车 500', expect: { amount: 500, category: '交通', note: '坐车' } },
  { text: '坐车500', expect: { amount: 500, category: '交通', note: '坐车' } },
  { text: '坐车500元', expect: { amount: 500, category: '交通', note: '坐车' } },
  { text: '坐车 500円', expect: { amount: 500, category: '交通', note: '坐车' } },
  { text: '坐车500日元', expect: { amount: 500, category: '交通', note: '坐车' } },
  { text: '坐车500现金', expect: { amount: 500, category: '交通', note: '坐车' } },
  { text: '坐车 500 现金', expect: { amount: 500, category: '交通', note: '坐车' } },
  { text: '坐车500打手机', expect: { amount: 500, category: '交通', note: '坐车' } },
  { text: '坐车五百', expect: { amount: 500, category: '交通', note: '坐车' } },

  // —— 交通新词 ——
  { text: '乘车 300', expect: { amount: 300, category: '交通' } },
  { text: '搭车200', expect: { amount: 200, category: '交通' } },
  { text: '车费 150', expect: { amount: 150, category: '交通' } },
  { text: '车票 180', expect: { amount: 180, category: '交通' } },
  { text: '电车 280', expect: { amount: 280, category: '交通' } },
  { text: '地铁 210', expect: { amount: 210, category: '交通' } },
  { text: 'JR 460', expect: { amount: 460, category: '交通' } },
  { text: '坐JR 460', expect: { amount: 460, category: '交通' } },
  { text: '新干线 13000', expect: { amount: 13000, category: '交通' } },
  { text: '巴士 220', expect: { amount: 220, category: '交通' } },
  { text: '公交 180', expect: { amount: 180, category: '交通' } },
  { text: '公交车 180', expect: { amount: 180, category: '交通' } },
  { text: '大巴 3500', expect: { amount: 3500, category: '交通' } },
  { text: '打车 800', expect: { amount: 800, category: '交通' } },
  { text: '出租车 1200', expect: { amount: 1200, category: '交通' } },
  { text: '的士 900', expect: { amount: 900, category: '交通' } },
  { text: '打的 900', expect: { amount: 900, category: '交通' } },
  { text: '加油 6000', expect: { amount: 6000, category: '交通' } },
  { text: '油费 6000', expect: { amount: 6000, category: '交通' } },
  { text: '停车 400', expect: { amount: 400, category: '交通' } },
  { text: '高速 2500', expect: { amount: 2500, category: '交通' } },
  { text: '机票 28000', expect: { amount: 28000, category: '交通' } },
  { text: '飞机 28000', expect: { amount: 28000, category: '交通' } },
  { text: '船票 4000', expect: { amount: 4000, category: '交通' } },
  { text: 'Suica 3000', expect: { amount: 3000, category: '交通' } },
  { text: '给西瓜卡充值 3000', expect: { amount: 3000, category: '交通' } },
  { text: '西瓜卡充卡 2000', expect: { amount: 2000, category: '交通' } },

  // —— 冲突：不能误判成交通 ——
  { text: '充话费 3000', expect: { amount: 3000, category: '电话费' } },
  { text: '充话费3000', expect: { amount: 3000, category: '电话费' } },
  { text: '买购物车 200', expect: { amount: 200, category: '购物' } },
  { text: '购物车 200', expect: { amount: 200, category: '购物' } },
  { text: '出租屋 80000', expect: { amount: 80000, category: '其他' } },
  { text: '房租 80000', expect: { amount: 80000, category: '其他' } },

  // —— 吃饭 / 水电网络 / 医疗 / 娱乐 / 购物 日常说法 ——
  { text: '午饭 800', expect: { amount: 800, category: '吃饭' } },
  { text: '外卖 1200', expect: { amount: 1200, category: '吃饭' } },
  { text: '咖啡 450', expect: { amount: 450, category: '吃饭' } },
  { text: '奶茶 380', expect: { amount: 380, category: '吃饭' } },
  { text: '早餐 350', expect: { amount: 350, category: '吃饭' } },
  { text: '火锅 5000', expect: { amount: 5000, category: '吃饭' } },
  { text: '居酒屋 4000', expect: { amount: 4000, category: '吃饭' } },
  { text: '话费 2000', expect: { amount: 2000, category: '电话费' } },
  { text: '宽带 5000', expect: { amount: 5000, category: '网费' } },
  { text: 'WiFi 5000', expect: { amount: 5000, category: '网费' } },
  { text: '燃气 4200', expect: { amount: 4200, category: '煤气费' } },
  { text: '药店买药 600', expect: { amount: 600, category: '医疗' } },
  { text: '看病 3000', expect: { amount: 3000, category: '医疗' } },
  { text: '体检 8000', expect: { amount: 8000, category: '医疗' } },
  { text: '理发 4000', expect: { amount: 4000, category: '其他' } },
  { text: 'KTV 6000', expect: { amount: 6000, category: '娱乐' } },
  { text: '网购 2500', expect: { amount: 2500, category: '购物' } },
  { text: '电话费 2000', expect: { amount: 2000, category: '电话费' } },
];

const PAY_WORDS = /现金付的|现金支付|现金付|现金|打手机|手机付的|手机支付|手机付|扫码付的|扫码支付|扫码付|扫码|微信支付|支付宝|PayPay/i;
let fail = 0;
for (const c of cases) {
  const r = parseExpense(c.text, TODAY);
  const bad = [];
  for (const [k, v] of Object.entries(c.expect)) {
    if (k === 'payment') continue; // 不再区分、不再断言付款方式
    const want = k === 'category' ? (ZH_TO_KEY[v] || v) : v; // 旧用例写的是中文名，这里映射成语言无关的 key
    if (r[k] !== want) bad.push(`${k}: 期望 ${JSON.stringify(want)}，实际 ${JSON.stringify(r[k])}`);
  }
  if (r.payment !== '') bad.push(`payment 应为空字符串，实际 ${JSON.stringify(r.payment)}`);
  if (PAY_WORDS.test(r.note || '')) bad.push(`用途里还留着付款说法：${JSON.stringify(r.note)}`);
  if (bad.length) { fail++; console.log(`✗ 「${c.text}」\n    ${bad.join('\n    ')}\n    完整结果 ${JSON.stringify(r)}`); }
  else console.log(`✓ 「${c.text}」→ ${JSON.stringify(r)}`);
}
console.log(fail === 0 ? `\n全部 ${cases.length} 句通过` : `\n${fail} 句失败`);
process.exit(fail ? 1 : 0);
