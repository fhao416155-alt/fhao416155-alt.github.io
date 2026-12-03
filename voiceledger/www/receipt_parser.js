/* 拍小票记账 · 小票文字解析（纯本地）
 * parseReceipt(ocrText, todayISO) -> { amount, category, date, payment, store, note, amountLine }
 *  - 合计：优先 合計/合计/お会計/総計/ご請求額/税込/お買上げ 等行；避开 小計/お預り/お釣り/釣銭/ポイント/税額 等行
 *  - 数字：¥ ￥ 円、千分位逗号、全角数字（先做 NFKC 归一化）
 *  - 分类：按店名和品名关键词打分，默认「购物」
 *  - 日期：小票上有就用（西暦/令和/月日），否则今天
 *  - 付款：不再区分；payment 固定写空字符串（旧账里的值保留不展示）
 */
(function (global) {
  'use strict';

  function normalize(text) {
    var s = String(text || '');
    try { s = s.normalize('NFKC'); } catch (e) {}
    s = s.replace(/[\u00A5\uFFE5]/g, '¥').replace(/[‐‑‒–—―ー－]/g, function (c) { return c === 'ー' ? 'ー' : '-'; });
    s = s.replace(/\$\s*(?=\d)/g, '¥');                       // 英文小票的 $ 当作金额标记
    s = s.replace(/\r/g, '\n').replace(/[ \t\u00A0\u3000]+/g, ' ');
    return s;
  }
  function splitLines(s) {
    return s.split('\n').map(function (l) { return l.trim(); }).filter(function (l) { return l.length > 0; });
  }
  function squeeze(l) { return l.replace(/([\u3040-\u9fff]) +(?=[\u3040-\u9fff])/g, '$1'); }
  function stripParens(l) {
    return l.replace(/\([^)]*\)/g, ' ').replace(/\[[^\]]*\]/g, ' ').replace(/<[^>]*>/g, ' ').replace(/\s+/g, ' ').trim();
  }

  // ---------------------------------------------------------------- 金额
  // 命中这些词的行不当「合计」用
  var NEG = /小計|小计|サブ\s*トータル|sub\s*total|預り|預かり|お預|あずかり|お釣|おつり|釣銭|釣り銭|釣り|つり銭|change|ポイント|point|pt\b|税額|消費税|内税|内消費|外税|税率|対象|割引|値引|クーポン|coupon|discount|おつり|残高|チャージ残|バランス|電話|TEL|登録番号|レジ|No\.|伝票|会員|カード番号|有効|点数|個数|数量|^\s*\d+\s*点|\bitems?\b|\bqty\b|quantity|\btendered\b|cash\s+(?:given|received)|\btips?\b|gratuity|\bsavings?\b|you\s+saved|\bauth\b|approval|\border\s*#|\bserver\b|\bcashier\b|\bphone\b|\bref\s*#/i;
  // 英文税额行（TOTAL TAX / SALES TAX 0.80）要排除；但 TOTAL (INCL. TAX) 是合计，不排除
  var NEG_TAX = /\b(?:sales\s+)?tax\b|\bvat\b|\bgst\b/i;
  // 合計词，权重越高越优先
  var KEY = [
    [100, /税込\s*(合計|総計|計|金額|お買上|お会計|請求)|(合計|総計|お会計|お買上[げ]?|請求)\s*[（(]?税込/],
    [90, /お?会計|合計|合计|総計|总计|總計|ご請求額|ご請求金額|請求金額|請求額|領収金額|領収額|ご?利用金額|お支払[い]?(合計|金額)|お買上[げ]?(合計|金額|計)?|お買い上げ(合計|金額|計)?|実付|应付|應付|付款金额|总额|total|amount\s*due|grand\s*total|balance\s*due/i],
    [70, /税込/],
    [60, /運賃|料金|代金|お代|ご利用料金|ご請求|金額/],
    [30, /お支払|支払|クレジット|カード|現金|電子マネー|paypay|ペイ|suica|waon|nanaco/i]
  ];

  // 找一行里的金额。返回 [{value, marked, idx}]
  var NUM_RE = /(¥)?\s*(\d{1,3}(?:,\d{3})+|\d+)(\.\d+)?\s*(円|¥|yen\b|jpy\b)?/gi;
  function amountsIn(line) {
    var out = [], m;
    NUM_RE.lastIndex = 0;
    while ((m = NUM_RE.exec(line)) !== null) {
      var raw = m[2];
      var frac = m[3] || '';
      var after = line.charAt(m.index + m[0].length);
      var st = m.index + Math.max(0, m[0].search(/\S/));
      var before = st > 0 ? line.charAt(st - 1) : '';
      if (before === ' ' && !m[1] && st > 1 && /[A-Za-z]/.test(line.charAt(st - 2)) && /^[A-Za-z]{1,3}$/.test((line.slice(0, st - 1).match(/[A-Za-z#]+$/) || [''])[0]) && /(?:no|id|t|tel|r)$/i.test((line.slice(0, st - 1).match(/[A-Za-z#]+$/) || [''])[0])) continue; // No 12 / T 1234 样的编号
      var digits = raw.replace(/,/g, '');
      if (digits.length > 7) continue;                                  // 电话/登録番号
      if (/[点個枚本%％kg:：/×xX]/.test(after) && !m[4] && !m[1]) continue; // 3点、20%、12:30、2026/12/03
      if (/[%％]/.test(after)) continue;
      if (/[:：/-]/.test(before) && !m[1]) continue;
      if (/[A-Za-z#]/.test(before) && !m[1]) continue;                 // T1234…、No12
      var v = Math.round(parseFloat(digits + frac));
      if (!(v > 0)) continue;
      out.push({ value: v, marked: !!(m[1] || m[4]) || /,/.test(raw), idx: m.index });
    }
    return out;
  }
  function pureAmountLine(l) { return /^(¥\s*)?-?\d{1,3}(,\d{3})*(\.\d+)?\s*円?$|^(¥\s*)?\d+\s*円?$/.test(l); }

  function findTotal(lines) {
    var cands = [];
    for (var i = 0; i < lines.length; i++) {
      var raw = lines[i];
      var l = squeeze(stripParens(raw));
      if (NEG.test(l)) continue;
      if (NEG_TAX.test(l) && !/incl|inc\.|included/i.test(l)) continue;
      var weight = 0, kidx = -1;
      for (var k = 0; k < KEY.length; k++) {
        var km = KEY[k][1].exec(l);
        if (km) { weight = KEY[k][0]; kidx = km.index; break; }
      }
      var nums = amountsIn(l);
      if (weight > 0) {
        var chosen = null;
        // 取关键词后面的第一个金额；关键词后没有就取整行最后一个
        for (var j = 0; j < nums.length; j++) { if (nums[j].idx >= kidx) { chosen = nums[j]; break; } }
        if (!chosen && nums.length) chosen = nums[nums.length - 1];
        if (!chosen) {
          // 标签和金额被拆成两行
          for (var d = 1; d <= 2 && i + d < lines.length; d++) {
            var nx = stripParens(lines[i + d]);
            if (pureAmountLine(nx)) { var a = amountsIn(nx); if (a.length) { chosen = a[0]; break; } }
            else if (NEG.test(nx)) break;
          }
        }
        if (chosen) cands.push({ weight: weight, value: chosen.value, line: raw, i: i });
      } else if (nums.length && /¥|円/.test(l)) {
        // 没有关键词、但明确带 ¥/円 的行：兜底
        var mx = nums.filter(function (n) { return n.marked; });
        if (mx.length) cands.push({ weight: 5, value: mx[mx.length - 1].value, line: raw, i: i });
      }
    }
    if (!cands.length) return null;
    var best = 0;
    cands.forEach(function (c) { if (c.weight > best) best = c.weight; });
    var top = cands.filter(function (c) { return c.weight === best; });
    var pick = top[0];
    if (best >= 60) { top.forEach(function (c) { if (c.value > pick.value) pick = c; }); }
    else if (best === 30) { pick = top[top.length - 1]; }
    else { top.forEach(function (c) { if (c.value > pick.value) pick = c; }); }
    return pick;
  }

  // ---------------------------------------------------------------- 日期
  function pad(n) { return (n < 10 ? '0' : '') + n; }
  function validDate(y, m, d) {
    if (!(m >= 1 && m <= 12 && d >= 1 && d <= 31)) return false;
    var dt = new Date(y, m - 1, d);
    return dt.getFullYear() === y && dt.getMonth() === m - 1 && dt.getDate() === d;
  }
  function iso(y, m, d) { return y + '-' + pad(m) + '-' + pad(d); }
  function addDaysISO(isoStr, n) {
    var p = isoStr.split('-'); var dt = new Date(+p[0], +p[1] - 1, +p[2] + n);
    return dt.getFullYear() + '-' + pad(dt.getMonth() + 1) + '-' + pad(dt.getDate());
  }
  function findDate(text, todayISO) {
    var tp = todayISO.split('-'), ty = +tp[0];
    var latest = addDaysISO(todayISO, 1), earliest = (ty - 5) + '-01-01';
    var found = [], m, re;
    function push(y, mo, d) {
      if (!validDate(y, mo, d)) return;
      var s = iso(y, mo, d);
      if (s > latest || s < earliest) return;
      found.push(s);
    }
    re = /(20\d{2})\s*[\/.\-年]\s*(\d{1,2})\s*[\/.\-月]\s*(\d{1,2})/g;
    while ((m = re.exec(text)) !== null) push(+m[1], +m[2], +m[3]);
    re = /令和\s*(\d{1,2})\s*年\s*(\d{1,2})\s*月\s*(\d{1,2})/g;
    while ((m = re.exec(text)) !== null) push(2018 + (+m[1]), +m[2], +m[3]);
    re = /(?:^|[^A-Za-z0-9])R\s*(\d{1,2})\s*[.\/\-年]\s*(\d{1,2})\s*[.\/\-月]\s*(\d{1,2})/g;
    while ((m = re.exec(text)) !== null) push(2018 + (+m[1]), +m[2], +m[3]);
    re = /(?:^|[^0-9\/.\-])(2\d|3\d)\s*[\/.\-]\s*(\d{1,2})\s*[\/.\-]\s*(\d{1,2})(?![0-9\/])/g;
    while ((m = re.exec(text)) !== null) push(2000 + (+m[1]), +m[2], +m[3]);
    // English: Dec 2, 2026 / December 02 2026 / 2 Dec 2026 / 12/02/2026
    var MN = { jan: 1, feb: 2, mar: 3, apr: 4, may: 5, jun: 6, jul: 7, aug: 8, sep: 9, oct: 10, nov: 11, dec: 12 };
    var MRE = '(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|jul(?:y)?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)';
    re = new RegExp(MRE + '\\.?\\s+(\\d{1,2})(?:st|nd|rd|th)?,?\\s+(20\\d{2})', 'gi');
    while ((m = re.exec(text)) !== null) push(+m[3], MN[m[1].toLowerCase().slice(0, 3)], +m[2]);
    re = new RegExp('(\\d{1,2})(?:st|nd|rd|th)?\\s+' + MRE + '\\.?,?\\s+(20\\d{2})', 'gi');
    while ((m = re.exec(text)) !== null) push(+m[3], MN[m[2].toLowerCase().slice(0, 3)], +m[1]);
    re = /(?:^|[^0-9\/.\-])(\d{1,2})\/(\d{1,2})\/(20\d{2})(?![0-9])/g;
    while ((m = re.exec(text)) !== null) { var a1 = +m[1], b1 = +m[2]; if (a1 > 12) push(+m[3], b1, a1); else push(+m[3], a1, b1); }
    if (!found.length) {
      re = /(\d{1,2})\s*月\s*(\d{1,2})\s*日/g;
      while ((m = re.exec(text)) !== null) {
        var y = ty, mo = +m[1], d = +m[2];
        if (iso(y, mo, d) > latest) y -= 1;
        push(y, mo, d);
      }
    }
    return found.length ? found[0] : todayISO;
  }

  // ---------------------------------------------------------------- 付款
  var MOBILE = /クレジット|クレカ|credit|visa|master\s*card|mastercard|jcb|amex|american\s*express|diners|カード|電子マネー|paypay|ペイペイ|楽天ペイ|rakuten\s*pay|d払い|d\s*払|au\s*pay|line\s*pay|メルペイ|merpay|suica|pasmo|icoca|交通系|\bid\b|quicpay|nanaco|waon|apple\s*pay|google\s*pay|qr|コード決済|スマホ|ic決済|信用卡|刷卡|微信|支付宝|alipay|wechat/i;
  function findPayment(text) {
    // 找零/预付金额有正数 → 一定是现金（刷卡小票不会有お釣り）
    if (/(お預り?|お預かり|お釣り?|おつり|釣銭|釣り銭|找零|找钱)\s*[:：]?\s*¥?\s*[1-9]/.test(text)) return 'cash';
    if (MOBILE.test(text)) return 'mobile';
    if (/現金|cash|现金/i.test(text)) return 'cash';
    return 'mobile';
  }

  // ---------------------------------------------------------------- 分类
  var CAT_RULES = [
    ['transport', 3, /\buber\b|\btrain\b|\bsubway\b|\bbus fare\b|\bparking\b|\bfuel\b|gasoline|petrol|\btoll\b|airline|\bflight\b|タクシー|taxi|乗車券|乗車|切符|運賃|新幹線|特急券|急行券|指定席|自由席|地下鉄|メトロ|JR|ＪＲ|私鉄|ＥＴＣ|etc利用|高速道路|通行料|ガソリン|レギュラー|ハイオク|軽油|給油|セルフ給油|コインパーキング|パーキング|駐車|タイムズ|バス\b|バス運賃|出租|地铁|火车|电车|机票|航空|空港|フェリー|乗船/i],
    ['transport', 1, /駅|電鉄|鉄道|交通/],
    ['food', 3, /restaurant|\bcoffee\b|\bbar\s*&\s*grill\b|pizza|burger|sushi|ramen|\bkitchen\b|\bdiner\b|bistro|bakery|\bnoodles?\b|steak|\bgrill\b|\bbbq\b|dine[- ]in|take[- ]?out|starbucks|mcdonald|\bbrunch\b|\blunch\b|\bdinner\b|居酒屋|レストラン|ランチ(?!パック)|ディナー|食堂|ラーメン|らーめん|拉麺|寿司|鮨|焼肉|焼鳥|焼き鳥|串|天ぷら|うどん|そば|蕎麦|カレー|牛丼|丼|定食|カフェ|cafe|喫茶|飲食|ご飲食|お通し|飲み放題|生ビール|ハイボール|テーブル|卓番|席料|チャージ料|ファミレス|ガスト|サイゼリヤ|マクドナルド|モスバーガー|ケンタッキー|すき家|吉野家|松屋|なか卯|スターバックス|スタバ|ドトール|タリーズ|コメダ|餐厅|餐廳|餐馆|餐館|中餐|饭店|火锅|咖啡|奶茶|麻婆|炒饭|饺子|ベーカリー|パン屋|ステーキ|イタリアン|中華|ピザ|バーガー|ダイニング|バル\b|酒場|ビストロ/i],
    ['food', 1, /珈琲|コーヒー|ドリンク|ビール|ワイン|日本酒|サワー|ごはん|ライス/],
    ['medical', 3, /hospital|\bclinic\b|pharmacy|\bdental\b|dentist|medical|prescription|病院|クリニック|診療|診察|医院|歯科|調剤|処方|眼科|皮膚科|内科|整形外科|医療|保険点数|診断/i],
    ['entertainment', 3, /\bmovie|theat(?:er|re)|karaoke|bowling|museum|admission|arcade|concert|映画|シネマ|cinema|カラオケ|ボウリング|ボーリング|ゲームセンター|ゲーセン|入場料|入館料|遊園地|美術館|博物館|ライブ|コンサート|チケット|ネットカフェ|漫画喫茶|温泉|スパ\b/i],
    ['shopping', 2, /supermarket|\bmarket\b|\bmart\b|\bmall\b|convenience|7-eleven|lawson|family\s*mart|drugstore|uniqlo|daiso|grocer(?:y|ies)|\bstore\b|セブン[-ー ]?イレブン|セブンイレブン|ローソン|ファミリーマート|ファミマ|ミニストップ|デイリーヤマザキ|ニューデイズ|newdays|コンビニ|スーパー|マーケット|マート|ストア|ドラッグ|薬局|マツモトキヨシ|マツキヨ|ツルハ|サンドラッグ|ウエルシア|スギ薬局|ココカラ|コスモス|ダイソー|セリア|キャンドゥ|ドン・?キホーテ|ドンキ|イオン|ライフ|西友|サミット|まいばすけっと|業務スーパー|OK\s*ストア|オーケー|イトーヨーカドー|トップバリュ|ユニクロ|無印|ヨドバシ|ビックカメラ|ヤマダ電機|ニトリ|ホームセンター|百貨店|デパート|商店|量販|アマゾン|amazon|楽天|超市|便利店|商场|百货/i]
  ];
  function findCategory(text) {
    var score = {};
    CAT_RULES.forEach(function (r) {
      var re = new RegExp(r[2].source, r[2].flags.indexOf('g') >= 0 ? r[2].flags : r[2].flags + 'g');
      var m, n = 0;
      while ((m = re.exec(text)) !== null) { n++; if (m[0].length === 0) re.lastIndex++; if (n >= 3) break; }
      if (n) score[r[0]] = (score[r[0]] || 0) + n * r[1];
    });
    var best = 'shopping', bestScore = 0;
    ['transport', 'medical', 'entertainment', 'shopping', 'food'].forEach(function (c) {
      if ((score[c] || 0) > bestScore) { best = c; bestScore = score[c]; }
    });
    return best;
  }

  // ---------------------------------------------------------------- 店名
  var STORE_HINT = /店|ストア|マート|スーパー|ドラッグ|薬局|屋|亭|軒|カフェ|食堂|タクシー|交通|株式会社|有限会社|イレブン|ローソン|ファミリーマート|ファミマ|ミニストップ|マツモトキヨシ|ダイソー|イオン|ライフ|西友|ユニクロ|ヨドバシ|クリニック|病院|マクドナルド|スターバックス|ドトール|吉野家|すき家|松屋|ガスト|サイゼリヤ|(?:^|\s)[A-Za-z][A-Za-z0-9&' .-]{2,}$/;
  var STORE_SKIP = /thank\s*you|welcome|invoice|cashier|\bserver\b|\border\b|\btable\b|\btotal\b|\bsubtotal\b|\bdate\b|領収|レシート|receipt|TEL|電話|〒|https?:|www\.|登録番号|T\d{10,}|\d{4}\s*[\/.年-]\s*\d{1,2}|^\d|お買上|ありがとう|いらっしゃいませ|毎度|またのお越し|合計|小計|¥|円|担当|レジ|伝票|No\.|クレジット|カード|様$|税込|税抜|軽減税率|対象/i;
  function findStore(lines) {
    var cands = [];
    for (var i = 0; i < Math.min(lines.length, 8); i++) {
      var l = lines[i].replace(/^[*＊\-=_・\s]+|[*＊\-=_・\s]+$/g, '');
      if (l.length < 2 || l.length > 40) continue;
      if (STORE_SKIP.test(l)) continue;
      if (!/[\u3040-\u30ff\u3400-\u9fffA-Za-z]/.test(l)) continue;
      cands.push(l);
    }
    if (!cands.length) return '';
    var hit = cands.filter(function (c) { return STORE_HINT.test(c); });
    var s = (hit.length ? hit[0] : cands[0]);
    s = s.replace(/\s{2,}/g, ' ');
    return s.length > 20 ? s.slice(0, 20) : s;
  }

  function parseReceipt(ocrText, todayISO) {
    var text = normalize(ocrText);
    var lines = splitLines(text);
    var total = findTotal(lines);
    var store = findStore(lines);
    return {
      amount: total ? total.value : null,
      amountLine: total ? total.line : '',
      category: findCategory(squeeze(text)),
      date: findDate(text, todayISO),
      payment: '',
      store: store,
      note: store || ''
    };
  }

  var api = { parseReceipt: parseReceipt, normalize: normalize };
  global.ReceiptParser = api;
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
})(typeof window !== 'undefined' ? window : globalThis);
