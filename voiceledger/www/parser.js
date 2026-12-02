/* 语音记账 · 本地解析器（纯本地运行，不调任何服务器）
 * parseExpense(text, todayISO) -> { amount, category, note, payment, date, raw }
 * 规则（用户逐条定下）：
 *  - 金额：阿拉伯数字或中文数字（五百、六百八、八百六十、三千、八千五…）
 *  - 类别 11 个，按关键词归类；没说清用途/判断不了 → 「其他」，不许瞎猜
 *  - 用途：取话里说的那件事（如「午饭」「打车去机场」「买东西」）
 *  - 付款：说到「现金」记现金；说到「手机付/扫码」记手机；没说默认手机付款
 *  - 日期：没说默认今天；「昨天」记昨天；只说月份没说日子记到该月最后一天；
 *          说了具体日子按那天记
 */
(function (global) {
  'use strict';

  var DIGITS = { '零': 0, '一': 1, '二': 2, '两': 2, '三': 3, '四': 4, '五': 5, '六': 6, '七': 7, '八': 8, '九': 9 };
  var UNITS = { '十': 10, '百': 100, '千': 1000, '万': 10000 };
  var CN_NUM = '零一二两三四五六七八九十百千万';

  function chineseToNumber(str) {
    if (!str) return null;
    var result = 0, num = 0, lastUnit = 1, pendingZero = false, hasAny = false;
    for (var i = 0; i < str.length; i++) {
      var ch = str.charAt(i);
      if (Object.prototype.hasOwnProperty.call(DIGITS, ch)) {
        hasAny = true;
        if (DIGITS[ch] === 0) { pendingZero = true; num = 0; }
        else { num = DIGITS[ch]; }
      } else if (Object.prototype.hasOwnProperty.call(UNITS, ch)) {
        hasAny = true;
        var u = UNITS[ch];
        if (u === 10000) {
          result = (result + num) * u;
          num = 0; lastUnit = 1;
        } else {
          result += (num === 0 ? 1 : num) * u;
          num = 0; lastUnit = u;
        }
        pendingZero = false;
      } else {
        return null;
      }
    }
    if (!hasAny) return null;
    if (num > 0) {
      if (pendingZero) result += num;
      else if (lastUnit >= 100) result += num * (lastUnit / 10); // 六百八=680、八千五=8500 的口语简读
      else result += num;
    }
    return result;
  }

  function smallNumber(str) {
    if (/^\d+$/.test(str)) return parseInt(str, 10);
    return chineseToNumber(str);
  }

  function pad(n) { return (n < 10 ? '0' : '') + n; }
  function fmt(y, m, d) { return y + '-' + pad(m) + '-' + pad(d); }
  function lastDay(y, m) { return new Date(y, m, 0).getDate(); } // m 为 1-12
  function shiftDays(iso, delta) {
    var p = iso.split('-');
    var d = new Date(+p[0], +p[1] - 1, +p[2] + delta);
    return fmt(d.getFullYear(), d.getMonth() + 1, d.getDate());
  }

  var NUM_GROUP = '(\\d{1,2}|[' + CN_NUM + ']{1,3})';

  function parseDate(text, todayISO) {
    var tp = todayISO.split('-');
    var ty = +tp[0], tm = +tp[1];
    var m;
    if (/前天/.test(text)) return { date: shiftDays(todayISO, -2), matched: '前天' };
    if (/昨天|昨日/.test(text)) return { date: shiftDays(todayISO, -1), matched: '昨天' };
    if (/上个月|上月/.test(text)) {
      var pm = tm - 1, py = ty;
      if (pm < 1) { pm = 12; py -= 1; }
      return { date: fmt(py, pm, lastDay(py, pm)), matched: '上个月' };
    }
    m = text.match(new RegExp(NUM_GROUP + '\\s*月份?\\s*' + NUM_GROUP + '\\s*[号日]'));
    if (m) {
      var mo = smallNumber(m[1]), da = smallNumber(m[2]);
      if (mo >= 1 && mo <= 12 && da >= 1 && da <= 31) {
        var y1 = ty; if (mo > tm) y1 -= 1;
        da = Math.min(da, lastDay(y1, mo));
        return { date: fmt(y1, mo, da), matched: m[0] };
      }
    }
    m = text.match(new RegExp(NUM_GROUP + '\\s*月份'));
    if (!m) m = text.match(new RegExp(NUM_GROUP + '\\s*月(?!\\d)'));
    if (m) {
      var mo2 = smallNumber(m[1]);
      if (mo2 >= 1 && mo2 <= 12) {
        var y2 = ty; if (mo2 > tm) y2 -= 1;
        return { date: fmt(y2, mo2, lastDay(y2, mo2)), matched: m[0] };
      }
    }
    if (/今天|今日/.test(text)) return { date: todayISO, matched: '今天' };
    return { date: todayISO, matched: '' };
  }

  function parseAmount(text) {
    var m = text.match(/\d+(?:\.\d+)?/);
    if (m) return { amount: parseFloat(m[0]), matched: m[0] };
    m = text.match(new RegExp('[' + CN_NUM + ']+'));
    if (m) {
      var v = chineseToNumber(m[0]);
      if (v !== null && v > 0) return { amount: v, matched: m[0] };
    }
    return { amount: null, matched: '' };
  }

  /* 关键词按「最长优先」匹配：同一句话里更具体的词赢（电话费 > 电费，车票 > 买）。
   * 不加单独的「车」，避免「购物车」被当成交通；「出租」不配「出租屋/房」。
   * 「充卡」只在给交通卡充值时用，不会碰到「充话费」。 */
  var CATEGORY_KEYWORDS = [
    ['电话费', ['电话费', '充话费', '手机费', '通讯费', '话费']],
    ['电费', ['电费']],
    ['水费', ['水道费', '自来水', '水费']],
    ['网费', ['网络费', '上网费', '宽带费', '网费', '宽带', 'Wi-Fi', 'WiFi']],
    ['煤气费', ['煤气费', '燃气费', '煤气', '燃气', '瓦斯']],
    ['交通', [
      '高速公路', '新干线', '新幹線', '公交车', '出租车', '飞机票', '交通卡', '西瓜卡',
      '交通费', '坐出租', '打出租', '乘车', '搭车', '坐车', '车费', '车票', '电车', '電車',
      '地铁', '巴士', '公交', '大巴', '客车', '班车', '打车', '的士', '打的',
      '加油', '油费', '停车费', '停车场', '停车', '高速费', '过路费', '高速',
      '机票', '飞机', '航班', '船票', '轮渡', '渡轮', '轮船',
      'JR', 'Suica', 'PASMO', 'ICOCA', '充卡', '交通'
    ]],
    ['吃饭', [
      '麦当劳', '肯德基', '星巴克', '居酒屋', '麻辣烫', '咖啡馆',
      '吃饭', '午饭', '晚饭', '早饭', '早餐', '午餐', '晚餐', '夜宵', '宵夜',
      '外卖', '拉面', '寿司', '饭团', '便当', '弁当', '盒饭', '定食',
      '食堂', '餐厅', '餐馆', '饭店', '咖啡', '奶茶', '汉堡', '火锅', '烧烤',
      '日料', '面条', '饺子', '炒饭', '米线', '小吃', '餐费', '食费'
    ]],
    ['医疗', ['感冒药', '医院', '诊所', '看病', '买药', '吃药', '药店', '药费', '处方', '医疗', '牙医', '眼科', '挂号', '体检', '打针', '输液', '药']],
    ['娱乐', ['演唱会', '电影票', '电影', '游戏', '娱乐', '唱歌', 'KTV', '旅游', '门票', '漫画', '酒吧']],
    ['购物', ['网络购物', '药妆', '购物', '超市', '商场', '百货', '日用品', '网购', '亚马逊', '乐天', '优衣库', '买']]
  ];
  var CATEGORIES = ['吃饭', '交通', '购物', '水费', '电费', '网费', '煤气费', '电话费', '娱乐', '医疗', '其他'];

  function keywordHits(text, kw) {
    if (/出租(?!屋|房)/.test(kw)) return /出租(?!屋|房)/.test(text);
    if (/[A-Za-z]/.test(kw)) {
      var lower = text.toLowerCase();
      var i = lower.indexOf(kw.toLowerCase());
      return i >= 0;
    }
    return text.indexOf(kw) >= 0;
  }

  function parseCategory(text) {
    var best = '其他', bestLen = 0;
    for (var i = 0; i < CATEGORY_KEYWORDS.length; i++) {
      var cat = CATEGORY_KEYWORDS[i][0];
      var kws = CATEGORY_KEYWORDS[i][1];
      for (var j = 0; j < kws.length; j++) {
        var kw = kws[j];
        if (kw.length > bestLen && keywordHits(text, kw)) {
          best = cat;
          bestLen = kw.length;
        }
      }
    }
    // 「出租」单独处理：出租车已在词表里；裸「出租」不算出租屋/房租
    if (2 > bestLen && /出租(?!屋|房)/.test(text)) {
      best = '交通';
      bestLen = 2;
    }
    return best;
  }

  function parseExpense(text, todayISO) {
    var raw = (text || '').trim();
    var d = parseDate(raw, todayISO);
    var rest = d.matched ? raw.replace(d.matched, ' ') : raw;

    var payment = 'mobile';
    if (/现金/.test(rest)) payment = 'cash';
    else if (/手机|扫码|微信|支付宝|PayPay/i.test(rest)) payment = 'mobile';

    var category = parseCategory(rest);

    var a = parseAmount(rest);

    // 用途：去掉日期、金额、付款说法和填充词，剩下的就是他说的那件事
    var note = rest;
    note = note.replace(/现金付的|现金支付|现金付|现金/g, ' ');
    note = note.replace(/打手机|手机付的|手机支付|手机付|扫码付的|扫码支付|扫码付|扫码|微信支付|支付宝/g, ' ');
    if (a.matched) note = note.replace(a.matched, ' ');
    note = note.replace(/花了|花费|是|一共|总共|付了|付的|付|了/g, ' ');
    note = note.replace(/元|块钱|块|日元|円|¥|￥/g, ' ');
    note = note.replace(/[，,、。.；;：:！!？?「」『』\s]+/g, ' ').trim();
    note = note.replace(/\s+/g, ' ');

    return {
      amount: a.amount,
      category: category,
      note: note,
      payment: payment,
      date: d.date,
      raw: raw
    };
  }

  var api = { parseExpense: parseExpense, chineseToNumber: chineseToNumber, CATEGORIES: CATEGORIES };
  global.LedgerParser = api;
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
})(typeof window !== 'undefined' ? window : globalThis);
