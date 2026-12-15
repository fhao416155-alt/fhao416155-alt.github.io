/* 语音记账 · 本地解析器（纯本地运行，不调任何服务器）
 * parseExpense(text, todayISO) -> { amount, category, note, payment, date, raw }
 * 规则（用户逐条定下）：
 *  - 金额：阿拉伯数字或中文数字（五百、六百八、八百六十、三千、八千五…）
 *  - 类别 11 个，按关键词归类；没说清用途/判断不了 → 「其他」，不许瞎猜
 *  - 用途：取话里说的那件事（如「午饭」「打车去机场」「买东西」）
 *  - 付款：说到「现金 / 打手机 / 扫码」等会从用途里去掉，但不再区分付款方式（不写入手机/现金）
 *  - 日期：没说默认今天；「昨天」记昨天；只说月份没说日子记到该月最后一天；
 *          说了具体日子按那天记
 *  - 多语言：中文 / 日本語 / English 的关键词、金额写法、日期说法都在这一个解析器里，不用先选语言；
 *          分类返回语言无关的 key（food / transport / … / other），显示名由界面按语言翻译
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

  var MONTH_RE = '(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|jul(?:y)?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)';
  var MONTH_NUM = { jan: 1, feb: 2, mar: 3, apr: 4, may: 5, jun: 6, jul: 7, aug: 8, sep: 9, oct: 10, nov: 11, dec: 12 };
  function monthOf(name) { return MONTH_NUM[String(name).toLowerCase().slice(0, 3)]; }

  function yearFor(mo, tm, ty) { return mo > tm ? ty - 1 : ty; }

  function parseDate(text, todayISO) {
    var tp = todayISO.split('-');
    var ty = +tp[0], tm = +tp[1];
    var m;
    // —— 相对说法：前天 / 昨天 / 一昨日 / 昨日 / yesterday ——
    if ((m = text.match(/前天|一昨日|おととい|おとつい|the day before yesterday|day before yesterday/i))) return { date: shiftDays(todayISO, -2), matched: m[0] };
    if ((m = text.match(/昨天|昨日|きのう|yesterday/i))) return { date: shiftDays(todayISO, -1), matched: m[0] };
    if ((m = text.match(/上个月|上月|先月|前月|last month(?:'s)?/i))) {
      var pm = tm - 1, py = ty;
      if (pm < 1) { pm = 12; py -= 1; }
      return { date: fmt(py, pm, lastDay(py, pm)), matched: m[0] };
    }
    // —— 具体到某月某日 ——
    m = text.match(new RegExp(NUM_GROUP + '\\s*月[份分]?\\s*' + NUM_GROUP + '\\s*[号日]'));
    if (m) {
      var mo = smallNumber(m[1]), da = smallNumber(m[2]);
      if (mo >= 1 && mo <= 12 && da >= 1 && da <= 31) {
        var y1 = yearFor(mo, tm, ty);
        da = Math.min(da, lastDay(y1, mo));
        return { date: fmt(y1, mo, da), matched: m[0] };
      }
    }
    // English: "Nov 15", "November 15th", "15 Nov", "15th of November"
    m = text.match(new RegExp('(?:^|[^a-z])' + MONTH_RE + '\\.?\\s+(\\d{1,2})(?:st|nd|rd|th)?(?![\\d:])', 'i'));
    if (m) {
      var emo = monthOf(m[1]), eda = parseInt(m[2], 10);
      if (emo && eda >= 1 && eda <= 31) {
        var ey = yearFor(emo, tm, ty);
        return { date: fmt(ey, emo, Math.min(eda, lastDay(ey, emo))), matched: m[0].replace(/^[^a-z]/i, '') };
      }
    }
    m = text.match(new RegExp('(?:^|[^\\d])(\\d{1,2})(?:st|nd|rd|th)?\\s+(?:of\\s+)?' + MONTH_RE + '(?![a-z])', 'i'));
    if (m) {
      var emo2 = monthOf(m[2]), eda2 = parseInt(m[1], 10);
      if (emo2 && eda2 >= 1 && eda2 <= 31) {
        var ey2 = yearFor(emo2, tm, ty);
        return { date: fmt(ey2, emo2, Math.min(eda2, lastDay(ey2, emo2))), matched: m[0].replace(/^[^\d]/, '') };
      }
    }
    // 只说月份：记到该月最后一天（11月份电费 / 11月分の電気代 / November electricity）
    m = text.match(new RegExp(NUM_GROUP + '\\s*月[份分]'));
    if (!m) m = text.match(new RegExp(NUM_GROUP + '\\s*月(?!\\d)'));
    if (m) {
      var mo2 = smallNumber(m[1]);
      if (mo2 >= 1 && mo2 <= 12) {
        var y2 = yearFor(mo2, tm, ty);
        return { date: fmt(y2, mo2, lastDay(y2, mo2)), matched: m[0] };
      }
    }
    m = text.match(new RegExp('(?:^|[^a-z])(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|jun(?:e)?|jul(?:y)?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)(?![a-z\\d])', 'i'));
    if (m) {
      var emo3 = monthOf(m[1]);
      var y3 = yearFor(emo3, tm, ty);
      return { date: fmt(y3, emo3, lastDay(y3, emo3)), matched: m[1] };
    }
    if ((m = text.match(/今天|今日|きょう|today/i))) return { date: todayISO, matched: m[0] };
    return { date: todayISO, matched: '' };
  }

  // ---------- 金额 ----------
  var EN_ONES = { zero: 0, one: 1, two: 2, three: 3, four: 4, five: 5, six: 6, seven: 7, eight: 8, nine: 9, ten: 10, eleven: 11, twelve: 12, thirteen: 13, fourteen: 14, fifteen: 15, sixteen: 16, seventeen: 17, eighteen: 18, nineteen: 19 };
  var EN_TENS = { twenty: 20, thirty: 30, forty: 40, fifty: 50, sixty: 60, seventy: 70, eighty: 80, ninety: 90 };

  function englishPhrase(text) {
    // five hundred / twelve hundred / two thousand five hundred / a thousand / thirty five
    var re = /[a-z]+/gi, m, words = [];
    while ((m = re.exec(text)) !== null) words.push({ w: m[0].toLowerCase(), i: m.index, e: m.index + m[0].length });
    function isNum(w) { return w in EN_ONES || w in EN_TENS || w === 'hundred' || w === 'thousand'; }
    for (var i = 0; i < words.length; i++) {
      var start = i, j = i;
      if ((words[i].w === 'a' || words[i].w === 'an') && i + 1 < words.length && (words[i + 1].w === 'hundred' || words[i + 1].w === 'thousand') && words[i + 1].i - words[i].e <= 2) { j = i + 1; }
      else if (!isNum(words[i].w)) continue;
      var last = j;
      for (var k = j + 1; k < words.length; k++) {
        var gap = text.slice(words[k - 1].e, words[k].i);
        if (!/^[\s-]+$/.test(gap)) break;
        if (isNum(words[k].w)) last = k;
        else if (words[k].w === 'and' && k + 1 < words.length && isNum(words[k + 1].w) && /^[\s-]+$/.test(text.slice(words[k].e, words[k + 1].i))) continue;
        else break;
      }
      var phrase = text.slice(words[start].i, words[last].e);
      var lowered = phrase.toLowerCase();
      var after = text.slice(words[last].e, words[last].e + 12).toLowerCase();
      var ok = /hundred|thousand/.test(lowered) || /^\s*(yen|jpy|bucks|dollars?)\b/.test(after);
      var v = englishToNumber(lowered);
      if (ok && v !== null && v > 0) return { amount: v, matched: phrase };
      i = last;
    }
    return null;
  }
  function englishToNumber(str) {
    var toks = str.split(/[\s-]+/), total = 0, cur = 0, any = false;
    for (var i = 0; i < toks.length; i++) {
      var w = toks[i];
      if (w === 'and') continue;
      if (w === 'a' || w === 'an') { cur += 1; continue; }
      if (w in EN_ONES) { cur += EN_ONES[w]; any = true; }
      else if (w in EN_TENS) { cur += EN_TENS[w]; any = true; }
      else if (w === 'hundred') { cur = (cur || 1) * 100; any = true; }
      else if (w === 'thousand') { total += (cur || 1) * 1000; cur = 0; any = true; }
      else return null;
    }
    return any ? total + cur : null;
  }

  /* 时间/日期表达式里的数字不是金额：「明天15:00去银行」不能记成 ¥15，
   * 「15号电费500」金额是 500 不是 15。提取金额前把这些表达式遮成等长空格
   * （保持下标不变，matched 仍是原文子串）。遮蔽类别一次枚举全：
   *  - 钟点：15:00 / 15点 / 15点半 / 15点30分 / 15時 / 十五点 / 三点半 / 3pm
   *  - 日期：15号 / 15日 / 十五号 / 11月15号（日期已先被 parseDate 剥掉，这里兜底）
   *  - 相对/时长：15分後 / 15分钟后 / 1時間後 / 2小时（停车2小时500，金额500）
   * 不遮：金额本身带单位的（15块/15元/15円）、「15:00买了15块的面包」后一个 15。 */
  var TIME_MASK_RES = [
    /\d{1,2}\s*[:：]\s*\d{2}(?!\d)/g,
    /(?:午前|午後|上午|下午|中午|晚上|早上|夜里|夜|朝|夕方|晩)?\s*\d{1,2}\s*(?:点|時|时)(?:\s*(?:半|\d{1,2}\s*分))?/g,
    new RegExp('[' + CN_NUM + '〇]{1,3}\\s*(?:点|時|时)(?:半|[' + CN_NUM + ']{1,3}分)?', 'g'),
    /\d{1,2}\s*(?:am|pm)\b/gi,
    /\d{1,2}\s*月(?:\s*\d{1,2}\s*[号日])?/g,
    /\d{1,2}\s*(?:号|日)(?!元)/g,
    new RegExp('[' + CN_NUM + '〇]{1,3}\\s*(?:号|日)(?!元)', 'g'),
    /\d+\s*(?:分後|分钟后|分后|時間後|小时后|時間|小时)/g,
    new RegExp('[' + CN_NUM + '〇]{1,3}\\s*(?:小时|時間)', 'g'),
    /\d+\s*(?:個|个|本|枚|つ|人|回|杯|瓶|盒|袋|斤|公里|km)/gi // 数量不是金额：「3時に3個買う」不能记 ¥3
  ];
  function maskTimeExpressions(text) {
    var out = text;
    for (var i = 0; i < TIME_MASK_RES.length; i++) {
      out = out.replace(TIME_MASK_RES[i], function (s) { return s.replace(/./g, ' '); });
    }
    return out;
  }

  function parseAmount(rawText) {
    var text = maskTimeExpressions(rawText);
    // 1) 阿拉伯数字：1,200 / 800 / 12.5 / 5千円 / 1.5万円 / 3万5千円 / 2k
    var re = /(\d{1,3}(?:,\d{3})+|\d+)(\.\d+)?(?:\s*(万|千|k(?![a-z])))?/gi, m = re.exec(text);
    if (m) {
      var num = parseFloat(m[1].replace(/,/g, '') + (m[2] || ''));
      var unit = (m[3] || '').toLowerCase();
      var end = m.index + m[0].length;
      if (unit === '万' || unit === '千') {
        var mult = unit === '万' ? 10000 : 1000;
        num = num * mult;
        var tail = text.slice(end), t2;
        if (unit === '万' && (t2 = tail.match(/^\s*(\d+(?:\.\d+)?)\s*千/))) { num += parseFloat(t2[1]) * 1000; end += t2[0].length; tail = text.slice(end); }
        if ((t2 = tail.match(/^\s*(\d{1,4})(?![\d.]|\s*[年月日号])/))) { num += parseInt(t2[1], 10); end += t2[0].length; }
      } else if (unit === 'k') num = num * 1000;
      return { amount: Math.round(num * 100) / 100, matched: text.slice(m.index, end) };
    }
    // 2) 汉字数字（五百 / 三千五百円 / 一万二千 / 八千五）：要有 十百千万，或后面跟着 元/円/块，免得把「二人」「一緒」当金额
    var cre = new RegExp('[' + CN_NUM + '〇]+', 'g'), cm;
    while ((cm = cre.exec(text)) !== null) {
      var s0 = cm[0];
      var tailC = text.slice(cm.index + s0.length, cm.index + s0.length + 3);
      var hasUnit = /[十百千万]/.test(s0) && !/^千(?=葉|代田)/.test(text.slice(cm.index));
      var hasCur = /^(?:块|元|円|日元|圆|塊|えん)/.test(tailC);
      if (!hasUnit && !hasCur) continue;
      var v = chineseToNumber(s0.replace(/〇/g, '零'));
      if (v !== null && v > 0) return { amount: v, matched: s0 };
    }
    // 3) English words
    var ep = englishPhrase(text);
    if (ep) return ep;
    return { amount: null, matched: '' };
  }

  /* 关键词按「最长优先」匹配：同一句话里更具体的词赢（电话费 > 电费，车票 > 买）。
   * 不加单独的「车」，避免「购物车」被当成交通；「出租」不配「出租屋/房」。
   * 「充卡」只在给交通卡充值时用，不会碰到「充话费」。
   * 中文 / 日本語 / English 的词放在同一张表里，不用先选语言；纯 ASCII 的词按「单词边界」匹配（taxi 不会命中 taxidermy）。
   * 太泛的词（买 / 買った / bought）放进 WEAK，只在没有别的词时才算。 */
  var CATEGORY_KEYWORDS = [
    ['phone', ['电话费', '充话费', '手机费', '通讯费', '话费',
      '電話代', '電話料金', '携帯代', '携帯料金', 'スマホ代', '通話料', '通信料', '通信費', 'テレホン',
      'phone bill', 'mobile bill', 'cell bill', 'cell phone bill', 'phone plan', 'mobile plan', 'data plan', 'top-up', 'top up', 'topup', 'airtime']],
    ['electricity', ['电费', '電気代', '電気料金', '電力', 'electricity', 'electric bill', 'electric', 'power bill']],
    ['water', ['水道费', '水道费', '自来水', '水费', '水道代', '水道料金', '水道', 'water bill', 'water fee', 'water charges']],
    ['internet', ['网络费', '上网费', '宽带费', '网费', '宽带', 'Wi-Fi', 'WiFi',
      'ネット代', 'ネット料金', 'インターネット', '光回線', 'プロバイダ', 'internet', 'broadband', 'wi-fi', 'wifi', 'fiber']],
    ['gas', ['煤气费', '燃气费', '煤气', '燃气', '瓦斯', 'ガス代', 'ガス料金', 'ガス', 'gas bill', 'city gas', 'gas']],
    ['transport', [
      '高速公路', '新干线', '新幹線', '公交车', '出租车', '飞机票', '交通卡', '西瓜卡',
      '交通费', '坐出租', '打出租', '乘车', '搭车', '坐车', '车费', '车票', '电车', '電車',
      '地铁', '巴士', '公交', '大巴', '客车', '班车', '打车', '的士', '打的',
      '加油', '油费', '停车费', '停车场', '停车', '高速费', '过路费', '高速',
      '机票', '飞机', '航班', '船票', '轮渡', '渡轮', '轮船',
      'JR', 'Suica', 'PASMO', 'ICOCA', '充卡', '交通',
      '交通費', '電車代', '地下鉄', 'メトロ', 'バス代', 'バス', 'タクシー', 'モノレール', '飛行機', '航空券', 'フェリー', '定期券', '切符', '乗車券', '回数券', '運賃',
      'ガソリン', '給油', '駐車場', '駐車', 'パーキング', '高速代', '高速道路', '通行料', 'ETC', 'ＥＴＣ',
      'taxi', 'cab', 'uber', 'lyft', 'train fare', 'train ticket', 'bus fare', 'bus ticket', 'train', 'subway', 'metro', 'tram', 'bus', 'shinkansen', 'bullet train', 'jr', 'suica', 'pasmo', 'icoca',
      'commute', 'commuter pass', 'fare', 'parking', 'toll', 'tolls', 'highway', 'gasoline', 'petrol', 'fuel', 'gas station', 'refuel', 'flight', 'flights', 'airfare', 'plane ticket', 'ferry', 'transit', 'transportation', 'transport'
    ]],
    ['food', [
      '麦当劳', '肯德基', '星巴克', '居酒屋', '麻辣烫', '咖啡馆',
      '吃饭', '午饭', '晚饭', '早饭', '早餐', '午餐', '晚餐', '夜宵', '宵夜',
      '外卖', '拉面', '寿司', '饭团', '便当', '弁当', '盒饭', '定食',
      '食堂', '餐厅', '餐馆', '饭店', '咖啡', '奶茶', '汉堡', '火锅', '烧烤',
      '日料', '面条', '饺子', '炒饭', '米线', '小吃', '餐费', '食费', '面包', '蛋糕',
      '食費', '昼ご飯', '昼食', 'ランチ', '夕食', '晩ご飯', '晩御飯', '夕飯', '朝食', '朝ご飯', 'ご飯', '外食', '飲み会', 'ラーメン', '寿司', 'うどん', 'そば', '焼肉', 'カフェ', 'コーヒー', '珈琲', 'お弁当', 'パン', '牛丼', 'カレー',
      'マクドナルド', 'マック', 'スタバ', 'スターバックス', '吉野家', 'すき家', 'ファミレス', 'ケーキ', 'お菓子', '飲み物', 'ジュース', 'ビール', 'レストラン', '喫茶', 'おにぎり', '食事', '出前', 'ウーバーイーツ', 'ディナー', 'おやつ', 'デザート',
      'breakfast', 'lunch', 'dinner', 'brunch', 'supper', 'meal', 'meals', 'eat out', 'eating out', 'restaurant', 'cafe', 'café', 'coffee', 'latte', 'tea', 'boba', 'bubble tea', 'milk tea', 'snack', 'snacks',
      'pizza', 'burger', 'sandwich', 'ramen', 'sushi', 'noodles', 'udon', 'bento', 'takeout', 'take-out', 'takeaway', 'uber eats', 'izakaya', 'drinks', 'beer', 'wine', 'sake', 'dessert', 'ice cream', 'starbucks', 'mcdonald', 'food'
    ]],
    ['medical', ['感冒药', '医院', '诊所', '看病', '买药', '吃药', '药店', '药费', '处方', '医疗', '牙医', '眼科', '挂号', '体检', '打针', '输液', '药',
      '病院', '医療費', '医院', 'クリニック', '診察', '診療', '歯医者', '歯科', '薬局', '薬代', '薬', '処方', '通院', '健康診断', '検診', '人間ドック', '皮膚科', '内科', '整形外科',
      'hospital', 'clinic', 'doctor', 'medicine', 'medication', 'pharmacy', 'prescription', 'dentist', 'dental', 'checkup', 'check-up', 'medical', 'cold medicine']],
    ['entertainment', ['演唱会', '电影票', '电影', '游戏', '娱乐', '唱歌', 'KTV', '旅游', '门票', '漫画', '酒吧',
      '映画館', '映画', 'カラオケ', 'ゲーム', 'ライブ', 'コンサート', '遊園地', 'テーマパーク', 'ディズニー', '旅行', '温泉', 'ボウリング', 'マンガ', '美術館', '博物館', '水族館', '動物園', 'パチンコ', 'ガチャ', 'チケット', 'ネットカフェ', '娯楽',
      'movie', 'movies', 'cinema', 'film', 'karaoke', 'game', 'games', 'gaming', 'concert', 'live show', 'theater', 'theatre', 'museum', 'aquarium', 'zoo', 'amusement park', 'theme park', 'disney', 'bowling', 'hot spring', 'onsen', 'travel', 'vacation', 'entertainment']],
    ['shopping', ['网络购物', '药妆', '购物', '超市', '商场', '百货', '日用品', '网购', '亚马逊', '乐天', '优衣库',
      '買い物', 'お買い物', '買物', 'ショッピング', 'スーパー', 'コンビニ', 'ドラッグストア', '通販', 'アマゾン', 'Amazon', '楽天', 'ユニクロ', '無印', 'ダイソー', '100均', '百均', 'ドンキ', '洋服', '靴', 'バッグ', '家電', 'ヨドバシ', 'ビックカメラ', '食料品', '食材', '雑貨', '文房具', '化粧品', '洗剤', 'ティッシュ', 'トイレットペーパー', 'シャンプー', 'パンツ', 'バスタオル',
      'shopping', 'groceries', 'grocery', 'supermarket', 'market', 'mall', 'store', 'convenience store', 'conbini', 'drugstore', 'amazon', 'rakuten', 'uniqlo', 'daiso', 'clothes', 'clothing', 'shoes', 'shirt', 'book', 'books', 'tissue', 'tissues', 'detergent', 'shampoo']]
  ];
  var WEAK = { shopping: ['买', '買った', '買う', '買い', '購入', 'buy', 'bought', 'purchase', 'purchased'] };
  var CATEGORIES = ['food', 'transport', 'shopping', 'water', 'electricity', 'internet', 'gas', 'phone', 'entertainment', 'medical', 'other'];
  // 旧版本直接把中文名存进账目；读旧数据时用它迁移
  var ZH_TO_KEY = { '吃饭': 'food', '交通': 'transport', '购物': 'shopping', '水费': 'water', '电费': 'electricity', '网费': 'internet', '煤气费': 'gas', '电话费': 'phone', '娱乐': 'entertainment', '医疗': 'medical', '其他': 'other' };

  var ASCII_RE = /^[\x20-\x7e]+$/;
  var wordCache = {};
  function asciiHit(lower, kw) {
    var re = wordCache[kw];
    if (!re) {
      var esc = kw.toLowerCase().replace(/[.*+?^${}()|[\]\\]/g, '\\$&').replace(/\s+/g, '\\s+');
      re = wordCache[kw] = new RegExp("(^|[^a-z])" + esc + "(?:s|es)?(?![a-z])");
    }
    return re.test(lower);
  }
  function keywordHits(text, lower, kw) {
    if (/出租(?!屋|房)/.test(kw)) return /出租(?!屋|房)/.test(text);
    if (ASCII_RE.test(kw)) return asciiHit(lower, kw);
    return text.indexOf(kw) >= 0;
  }

  function parseCategory(text) {
    var lower = text.toLowerCase();
    var best = 'other', bestLen = 0;
    for (var i = 0; i < CATEGORY_KEYWORDS.length; i++) {
      var cat = CATEGORY_KEYWORDS[i][0];
      var kws = CATEGORY_KEYWORDS[i][1];
      for (var j = 0; j < kws.length; j++) {
        var kw = kws[j];
        if (kw.length > bestLen && keywordHits(text, lower, kw)) {
          best = cat;
          bestLen = kw.length;
        }
      }
    }
    if (bestLen === 0) {
      for (var c in WEAK) {
        for (var w = 0; w < WEAK[c].length; w++) {
          if (keywordHits(text, lower, WEAK[c][w])) return c;
        }
      }
    }
    // 「出租」单独处理：出租车已在词表里；裸「出租」不算出租屋/房租
    if (2 > bestLen && /出租(?!屋|房)/.test(text)) {
      best = 'transport';
      bestLen = 2;
    }
    return best;
  }

  function parseExpense(text, todayISO) {
    var raw = (text || '').trim();
    // 全角数字/字母/符号统一成半角（１２００円 → 1200円）
    var norm = raw.normalize ? raw.normalize('NFKC') : raw;
    var d = parseDate(norm, todayISO);
    var rest = d.matched ? norm.replace(d.matched, ' ') : norm;

    // 付款词仍从用途里剥掉，但不再区分手机/现金（新账写入空字符串）
    var payment = '';

    var category = parseCategory(rest);
    var a = parseAmount(rest);

    // 用途：去掉日期、金额、付款说法和填充词，剩下的就是他说的那件事
    var note = rest;
    var hasKana = /[\u3040-\u30ff]/.test(note);
    note = note.replace(/现金付的|现金支付|现金付|现金/g, ' ');
    note = note.replace(/打手机|手机付的|手机支付|手机付|扫码付的|扫码支付|扫码付|扫码|微信支付|支付宝/g, ' ');
    note = note.replace(/現金払い|現金で|現金|クレジットカード|クレカ|カード払い|PayPay|ペイペイ|電子マネー|スマホ決済|QR決済|キャッシュレス/g, ' ');
    note = note.replace(/\b(?:paid\s+)?(?:in|by|with|using)\s+(?:cash|card|credit card|paypay|apple pay|google pay)\b|\b(?:cash|credit card|paypay|apple pay|google pay)\b/gi, ' ');
    note = maskTimeExpressions(note); // 先遮时间，免得删金额时误删「15:00」里的 15；用途里也不留时间残渣
    if (a.matched) note = note.replace(a.matched, ' ');
    if (!hasKana) note = note.replace(/花了|花费|是|一共|总共|付了|付的|付|了/g, ' ');
    note = note.replace(/元|块钱|块|日元|円|¥|￥/g, ' ');
    note = note.replace(/使いました|使った|払いました|払った|支払った|支払い|かかりました|かかった|でした|ました|えん/g, ' ');
    note = note.replace(/\b(?:i\s+)?(?:spent|paid|cost|costs|was|were|total|for|on|about|around|only|just)\b|\b(?:yen|jpy|bucks|dollars?|usd)\b|\$/gi, ' ');
    note = note.replace(/[，,、。.；;：:！!？?「」『』\s]+/g, ' ').trim();
    if (hasKana) note = note.replace(/^[をはがにでのと、\s]+|[をはがにでのと、\s]+$/g, '').trim();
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

  /* 每日页语音入口意图分流（纯函数，app.js 与 tests/intent.test.js 共用同一份逻辑）：
   *  - ledger：有明确金额（时间/日期数字已被遮蔽，不算金额）→ 直接记账
   *    例「明天交房租50000」「15:00买了15块的面包」不拦
   *  - memo：无金额 + 未来/待办意图 → 弹补填弹窗并高亮「记成备忘」
   *    例「明天15:00去银行」「下班买鸡蛋牛奶」「买鸡蛋牛奶」
   *  - ask：无金额也无意图 → 弹补填弹窗让用户补金额或改记备忘
   *    例「交电费」「明天」「嗯」
   * 返回 { type, expense }，expense 为 parseExpense 结果。 */
  var MEMO_INTENT = /(明天|后天|今晚|晚上|早上|下班|提醒|别忘了|记得|要去|去|预约|买|开会|周[一二三四五六日天]|星期|礼拜|\d{1,2}\s*(?:号|日)|\d+\s*(?:分後|分钟后|分后|時間後|小时后)|明日|明後日|あした|あさって|今晩|朝イチ|昼休み|退勤|仕事終わ|帰り|行く|行かな|買わな|買ってきて|買い物|買う|忘れず|忘れないで|予約|月末|来週|今週|tomorrow|remind|don't forget|after work)/i;
  var LIST_LIKE = /[と、・].+[と、・]/; // 纯列举清单：「卵と牛乳とネギ」
  function classifyVoiceIntent(text, todayISO) {
    var r = parseExpense(text, todayISO);
    if (r.amount !== null && r.amount > 0) return { type: 'ledger', expense: r };
    // 明确说过去的事（昨天买了咖啡没说金额）是补金额记账，不是备忘
    if (r.raw && !/昨天|前天|昨日|一昨日|yesterday/i.test(r.raw) && (MEMO_INTENT.test(r.raw) || LIST_LIKE.test(r.raw))) return { type: 'memo', expense: r };
    return { type: 'ask', expense: r };
  }

  var api = { parseExpense: parseExpense, chineseToNumber: chineseToNumber, maskTimeExpressions: maskTimeExpressions, classifyVoiceIntent: classifyVoiceIntent, MEMO_INTENT: MEMO_INTENT, CATEGORIES: CATEGORIES, ZH_TO_KEY: ZH_TO_KEY };
  global.LedgerParser = api;
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
})(typeof window !== 'undefined' ? window : globalThis);
