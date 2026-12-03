# 语音记账 · iOS App 工程（自带版）

《语音记账》的 iOS App 工程：Capacitor 8 壳，**记账页和数据全部打包进 App 本地**，
不加载任何线上地址、不依赖服务器，装好断网也能用。

- **Bundle ID**：`com.fhao.voiceledger`
- **App 名**：「语音记账」
- **网页应用**：`www/` 下的纯静态应用（`index.html` / `style.css` / `app.js` / `parser.js`），
  Capacitor 按标准 `webDir: 'www'` 打包进 App。**不再需要填任何地址。**
- **数据**：存在手机本地（WebView 的 localStorage），杀掉 App 重开数据还在。
- **语音**：App 内按住说话走原生插件 **@capacitor-community/speech-recognition（v8.0.0）**，
  调用 iOS 原生 Speech 框架；识别与解析全在本地完成。
- **首次启动**：本地无数据时自动种入用户原线上版的 4 笔账（电费 ¥500、吃饭 ¥500 现金、
  11 月份电费 ¥500（记在 11 月 30 日）、吃饭 ¥680，录入时间与原账一致），不会重复种入。

---

## 功能与规则（与线上版现行行为一致）

### 四个界面
- **每日**（主界面）：顶部日期可点开日期选择器跳到任意一天；不在今天时有「回到今天」按钮；
  大字显示当天总花费；当天账目按记录时间顺序排列（时间、用途、类别、金额）；补记到别的日子的账会标注实际录入时间。
- **周统计**：本周总额、按天柱状图和按天列表、类别汇总（可翻周）。
- **月统计**：本月总额、日均、类别汇总（可翻月）。
- **年统计**：今年总额、按月列表（12 个月）、月均、类别汇总（可翻年）。
- 所有统计一律按账目的**所属日期**算。

### 三种记账方式
1. **按住话筒说话**（微信式）：按下开始、松手结束；识别文字实时显示；
   松手后本地解析并**直接入账，不弹确认卡**；记完提示带「撤销」。
   按住期间识别引擎自己断了，会把已听到的先存好立刻续听，只在松手时提交完整一句话。
   只有完全没解析出金额时，才弹卡片让用户补填金额。
2. **打字一句话记账**：同一套解析，输完点「记账」直接入账。
3. **手动填金额记一笔**：金额、用途、类别、所属日期逐项填。

点任意一笔账可编辑（金额、类别、所属日期、用途）或删除。

### 本地解析规则（`www/parser.js`，纯本地，不调服务器）
- **金额**：阿拉伯数字或中文数字都行——五百、六百八（=680）、八百六十、三千、八千五（=8500）等。
- **类别**（共 11 个）：吃饭、交通、购物、水费、电费、网费、煤气费、电话费、娱乐、医疗、其他。
  按话里的关键词归类：午饭/吃饭→吃饭，打车→交通，买东西以及买纸巾/洗发水/洗衣液等日用消费→购物，
  话费→电话费，电费→电费，依此类推。**话里没说清用途、判断不了类别时一律归「其他」，不瞎猜。**
- **用途**：取话里说的那件事（如「午饭」「打车去机场」「买东西」），存进账目并在列表作主标题显示。
- **付款说法**：说到「现金 / 打手机 / 扫码」等会从用途里去掉，但不再区分、也不展示付款方式。旧账里若存过该字段会保留，界面不显示。
- **所属日期**：没说日期默认今天；说「昨天」记昨天；**只说月份没说日子**
  （如「11月份电费」「上个月话费」）**记到那个月最后一天**；说了具体日子（如「11月15号」）按那天记。
- 每笔账同时保留**录入时间**（记录时刻），补记的账能看出实际是什么时候录入的。

---

## 多语言（中文 / 日本語 / English）

- 顶栏右上角的 🌐 按钮打开语言选择；选择存在 `localStorage['voiceLedger.lang.v1']`。第一次启动按手机系统语言（zh / ja / en），其它语言退回中文。
- 词条放在 `www/lang_zh.js`、`lang_ja.js`、`lang_en.js`（`I18N.add('zh', {...})`）。**新功能只要往三个文件里加 key**；缺词条时自动退回中文，再退回 key 本身。
  - 占位符 `{name}`；数量单数形式可加 `key_1`（仅英文用到）；HTML 用 `data-i18n` / `data-i18n-ph` / `-aria` / `-alt` / `-title`，代码里用 `T('key', {…})`。
  - `node tests/i18n.test.js` 检查三种语言 key 一致、占位符一致、分类名齐全。想加第四种语言：新增 `lang_xx.js`、在 `i18n.js` 里登记 locale / OCR 语言即可。
- 账目里的分类存**语言无关的 key**（`food / transport / shopping / water / electricity / internet / gas / phone / entertainment / medical / other`），显示名随语言变。旧版本存的中文分类名在读取时自动迁移（账目和预算都是）。
- 语音识别语言 = 界面语言（`zh-CN / ja-JP / en-US`）；拍小票的 Vision 识别语言把界面语言排第一，其余两种也一起识别。
- 解析器同时认中日英三种说法（`parser.js` / `receipt_parser.js`），不用先选语言；测试：`tests/parser.test.js`（中文 76）、`parser_ja_en.test.js`（日 34 + 英 34）、`receipt.test.js`（35）、`receipt_ja_en.test.js`（10）。
- 货币固定 ¥（JPY）；App 名称在所有语言下都是「喵喵爱记账」。系统权限弹窗（麦克风/语音/相机/相册）由 `ios/App/App/{en,ja,zh-Hans}.lproj/InfoPlist.strings` 提供，**跟随手机系统语言，不跟 App 内选的语言**（iOS 的限制）。

## 工程结构

```
voice_ledger_app/
├─ www/                    # 记账网页应用本体（打包进 App）
│  ├─ index.html
│  ├─ style.css
│  ├─ app.js               # 界面逻辑、本地存储、原生语音桥接
│  └─ parser.js            # 本地解析器（浏览器/Node 通用，可单测）
├─ tests/
│  └─ parser.test.js       # 解析器测试：node tests/parser.test.js
├─ capacitor.config.ts     # appId / appName / webDir（无 server 配置）
├─ ios/                    # Capacitor 生成的 iOS 工程（CocoaPods）
│  └─ App/App/Info.plist   # 已写麦克风 + 语音识别权限说明（中文）
└─ .github/workflows/
   └─ testflight.yml       # GitHub Actions：打包并上传 TestFlight
```

原生语音插件接口约定（页面侧 `www/app.js` 已按此接好）：
- 插件对象：`window.Capacitor.Plugins.SpeechRecognition`
- 按下：先 `checkPermissions()` / `requestPermissions()`，再
  `start({ language: 'zh-CN', partialResults: true, maxResults: 2, popup: false })`
- 实时文字：监听 `partialResults` 事件，取 `matches[0]`
- 引擎自断续听：监听 `listeningState`，停止且手指还按着时，把已听到的存好重新 `start()`
- 松手：`stop()`，把存好的 + 最后一段拼成完整一句，交给本地解析入账
- 插件不可用时（电脑浏览器调试）自动回退 Web Speech API

---

## 已验证 / 未验证

### ✅ 已在本机验证
- 网页应用构建即静态文件，无构建步骤；`node --check` 语法通过。
- 解析器实测（`node tests/parser.test.js`，共 16 句全过），关键 5 句：
  - 「买东西500」→ 购物 / ¥500 / 今天
  - 「11月份电费五百」→ 电费 / ¥500 / 2026-11-30（月末）
  - 「昨天打车去机场花了八百六十，现金付的」→ 交通 / ¥860 / 昨天 / 用途「打车去机场」（「现金付的」从用途里去掉）
  - 「花了五百」→ 其他 / ¥500（没说用途不瞎猜）
  - 「买洗衣液五百」→ 购物 / ¥500
- 界面冒烟测试（jsdom 模拟 iPhone 环境跑通）：种子 4 笔正确入本地库、
  今日总额/列表正确、打字记账直接入账、无金额弹补填卡、
  周/月/年统计渲染正确、11 月能查到那笔月末电费。
- `npx cap sync ios` 跑通：`www/` 已同步进 `ios/App/App/public/`，
  生成的 `capacitor.config.json` 无 `server` 字段，SpeechRecognition 插件在册，
  Podfile 含 `CapacitorCommunitySpeechRecognition`。

### ⏳ 本机无法验证（需要用户侧实测）
- **iOS 编译**：本机没有 Xcode/CocoaPods，工程没有真正编译过；
  `pod install`、archive 是否一次通过，要等 GitHub Actions 跑了才知道。
- **真机语音效果**：原生识别在 iPhone 上的准确率、按住续听的实际表现，
  只能装到手机上实测；权限弹窗文案已配好（中文）。
- **localStorage 持久性**：WKWebView 本地存储在正常使用下会保留，
  但系统极端低存储时可能被清；重要数据建议用户偶尔截图备份（此为平台通性，非本工程独有）。

---

## 用户操作步骤（打包上架）

1. **建仓库推送**：在 GitHub 新建一个私有仓库，把本工程（不含 `node_modules/`，
   已被 `.gitignore` 排除）推上去。
2. **加 4 个 secrets**（仓库 Settings → Secrets and variables → Actions）：
   - `APP_STORE_CONNECT_API_KEY_ID`
   - `APP_STORE_CONNECT_API_ISSUER_ID`
   - `APP_STORE_CONNECT_API_PRIVATE_KEY`（.p8 密钥文件内容）
   - `APPLE_TEAM_ID`
3. **建 App 记录**：在 App Store Connect 里用 Bundle ID `com.fhao.voiceledger`
   新建一个 App 记录（名字「语音记账」），否则上传会失败。
4. **跑工作流**：GitHub 仓库 Actions 页手动运行 `testflight.yml`，
   它会装依赖、pod install、自动签名打包并上传到 TestFlight。
5. **TestFlight 安装**：构建处理完后在 iPhone 的 TestFlight 里安装，
   第一次按住说话会弹麦克风/语音识别授权，点允许；然后实测：
   连说两三笔、说一句带停顿的话（如「十一月份电费……五百」）、
   补记一笔上个月的话费看日期对不对。

> 报错就把 Actions 里失败那一步的日志截图发回来，逐个修——
> 和《宵禁楼》当时的流程一样，第一次跑不保证一遍过。

## 订阅：3 天免费试用 → 月付自动续订（build 11）

- 免费下载。商品：**自动续期订阅** `com.fhao.voiceledger.premium.monthly`（订阅组 Premium，月付，日本基准价 ¥200 起、其它地区 Apple 自动换算；新订阅用户 3 天免费试用 = introductory offer）。
- 没有有效订阅（含试用）时：查看旧账 / 统计 / 预算照常；**新增账目**（语音 / 打字 / 手动 / 拍小票）上锁并弹出付费墙。用户在付费墙点一次「开始 3 天免费试用」，系统 StoreKit 弹窗确认，之后每月自动续订；随时可取消（试用期内取消不扣款）。
- 状态机 `www/access.js`（纯 JS，`tests/access.test.js` 覆盖）：none / trial / active / cancelled / grace / retry / expired / revoked。真相来自 StoreKit 2（`Transaction.currentEntitlements` + 订阅 `status`），本地只缓存到期时间（localStorage + iOS 钥匙串），离线可用；`maxSeen` 防回拨系统时间。
- 原生：`plugins/capacitor-ledger-native`（Keychain + StoreKit 2：商品 / 价格 / 试用资格 / 购买 / 恢复 / 当前订阅状态 / `Transaction.updates` / 订阅管理页 `AppStore.showManageSubscriptions`）。
- 付费墙文案在 `lang_zh/ja/en.js` 的 `sub_*` / `pw_*`；价格一律用 StoreKit 返回的 `displayPrice`。
- 隐藏调试开关：「选择语言」面板里连点版本号 7 次 = 切换「强制上锁」（默认关；只能上锁，不能解锁）。
- 创建商品：运行 workflow `voiceledger-sub-setup`（`ci/asc_sub.py`，幂等；建订阅组 + 订阅 + 本地化 + 价格 + 销售范围 + 3 天免费试用 + 审核截图，**不提交审核**）。
- 应用名：日语界面 / 日语系统下桌面显示 にゃんこ家計簿（`ja.lproj/InfoPlist.strings`），中文 / 英文为 喵喵爱记账；ASC 应用记录名不变。
