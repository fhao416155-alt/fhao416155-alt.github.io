#!/usr/bin/env python3
"""Generates docs/{index,privacy,terms,support}.html (trilingual, static, GitHub Pages ready).
Edit the texts below and run:  python3 scripts/build-docs.py"""
import os, html
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'docs')
EMAIL = 'fhao416155@gmail.com'
DATE = {'ja': '2026年11月27日', 'zh': '2026年11月27日', 'en': 'November 27, 2026'}
APP = {'ja': 'にゃんにゃん宝さがし', 'zh': '喵喵寻宝记', 'en': 'Meow Treasure Hunt'}
DEV = 'HAO FENG'
M = f'<a href="mailto:{EMAIL}">{EMAIL}</a>'

def page(name, titles, body, home=False):
    metas = ''.join(f'<meta name="t-{l}" content="{html.escape(t)}">' for l, t in titles.items())
    back = '' if home else ('<p style="margin-top:22px"><a href="index.html" data-keep-lang>'
        '<span data-l="ja">← トップへ戻る</span><span data-l="zh">← 返回首页</span><span data-l="en">← Back to home</span></a></p>')
    doc = f'''<!doctype html>
<html lang="ja" data-lang="ja">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>{html.escape(titles['ja'])}</title>
{metas}
<meta name="description" content="にゃんにゃん宝さがし / 喵喵寻宝记 / Meow Treasure Hunt">
<meta name="theme-color" content="#1a0f08">
<link rel="icon" href="assets/favicon.png">
<link rel="apple-touch-icon" href="assets/apple-touch-icon.png">
<link rel="stylesheet" href="assets/site.css">
</head>
<body>
<div class="wrap">
<header class="top">
  <a class="brand" href="index.html" data-keep-lang><img src="assets/icon-256.png" alt=""><span><span data-l="ja">{APP['ja']}</span><span data-l="zh">{APP['zh']}</span><span data-l="en">{APP['en']}</span></span></a>
  <div class="langs" role="group" aria-label="Language"><button type="button" data-set="ja">日本語</button><button type="button" data-set="zh">中文</button><button type="button" data-set="en">English</button></div>
</header>
<main class="card">
{body}
{back}
</main>
<footer>© 2026 {DEV} · <a href="mailto:{EMAIL}">{EMAIL}</a></footer>
</div>
<script src="assets/site.js"></script>
</body>
</html>
'''
    open(os.path.join(ROOT, name), 'w').write(doc)

# ---------------------------------------------------------------- index
index = f'''
<div class="hero"><img src="assets/icon-256.png" alt=""></div>
<div data-l="ja"><h1 style="text-align:center">{APP['ja']}</h1><p class="meta" style="text-align:center">ねこの探検家とダンジョンをほり進む、かわいい宝さがしパズル</p></div>
<div data-l="zh"><h1 style="text-align:center">{APP['zh']}</h1><p class="meta" style="text-align:center">和小猫探险家一起层层下挖、躲开陷阱的治愈寻宝解谜游戏</p></div>
<div data-l="en"><h1 style="text-align:center">{APP['en']}</h1><p class="meta" style="text-align:center">Dig deeper with a little cat explorer in this cozy treasure-hunting puzzle game</p></div>
<nav class="links">
 <a href="privacy.html" data-keep-lang><span><span data-l="ja">プライバシーポリシー</span><span data-l="zh">隐私政策</span><span data-l="en">Privacy Policy</span><span class="d"><span data-l="ja">収集する情報と使い方</span><span data-l="zh">我们处理哪些信息、如何使用</span><span data-l="en">What we collect and how we use it</span></span></span></a>
 <a href="terms.html" data-keep-lang><span><span data-l="ja">利用規約</span><span data-l="zh">使用条款</span><span data-l="en">Terms of Use</span><span class="d"><span data-l="ja">アプリ内課金・広告・禁止事項</span><span data-l="zh">内购、广告与使用规则</span><span data-l="en">In-app purchase, ads and rules</span></span></span></a>
 <a href="support.html" data-keep-lang><span><span data-l="ja">サポート・よくある質問</span><span data-l="zh">帮助与常见问题</span><span data-l="en">Support &amp; FAQ</span><span class="d"><span data-l="ja">購入の復元・クラウドセーブ・アカウント削除</span><span data-l="zh">恢复购买 · 云存档 · 删除账号</span><span data-l="en">Restore purchases · Cloud save · Delete account</span></span></span></a>
 <a href="mailto:{EMAIL}"><span><span data-l="ja">お問い合わせ</span><span data-l="zh">联系我们</span><span data-l="en">Contact</span><span class="d">{EMAIL}</span></span></a>
</nav>
'''
page('index.html', {'ja': APP['ja'], 'zh': APP['zh'], 'en': APP['en']}, index, home=True)

# ---------------------------------------------------------------- privacy
GL = {
 'goog': 'https://policies.google.com/privacy',
 'fb': 'https://firebase.google.com/support/privacy',
 'ads': 'https://policies.google.com/technologies/ads',
 'partners': 'https://support.google.com/admob/answer/9012903',
 'apple': 'https://www.apple.com/legal/privacy/',
}
privacy = f'''
<section data-l="ja">
<h1>プライバシーポリシー</h1>
<p class="meta">「{APP['ja']}」（以下「本アプリ」）・制定日／最終更新日：{DATE['ja']}</p>
<p>本アプリは個人開発者 {DEV}（以下「当方」）が提供します。当方はお客様のプライバシーを大切にし、本ポリシーに従って情報を取り扱います。</p>
<h2>1. サインインせずに遊ぶ場合</h2>
<p>アカウント登録は不要です。進行状況・コイン・アイテム・実績・言語やサウンドの設定などのセーブデータは<b>お客様の端末内にのみ</b>保存され、当方のサーバーには送信されません。</p>
<h2>2. 取得する情報と利用目的</h2>
<table>
<tr><th>情報</th><th>取得するとき</th><th>利用目的</th><th>提供先・処理者</th></tr>
<tr><td>アカウント情報：ユーザーID（UID）、ログイン方法、メールアドレス（Apple の「メールを非公開」を選んだ場合は中継用アドレス）、表示名（Google の場合）</td><td>「Appleでサインイン」または「Googleでサインイン」を使ったとき（任意）</td><td>アカウントの識別、クラウドセーブの保存・復元</td><td>Apple、Google（Firebase Authentication）</td></tr>
<tr><td>クラウドセーブ：ゲームの進行データ（階層、コイン、アイテム、図鑑・実績、言語・サウンド設定）、保存日時、アプリのバージョン</td><td>サインイン中の自動保存／手動保存</td><td>機種変更や再インストール後の引き継ぎ</td><td>Google（Cloud Firestore、東京リージョン asia-northeast1）</td></tr>
<tr><td>広告に関する情報：広告識別子（IDFA、<b>トラッキングを許可した場合のみ</b>）、IP アドレス、端末の種類・OS、広告の表示・タップ状況など</td><td>広告を表示するとき（「広告を永久にオフ」購入者には広告SDKを起動しません）</td><td>広告の配信・表示回数の管理・効果測定・不正防止</td><td>Google（Google AdMob）とその広告パートナー</td></tr>
<tr><td>購入情報：商品ID、購入・復元の結果</td><td>アプリ内課金・購入の復元のとき</td><td>購入特典（広告なし）の付与</td><td>Apple（App Store）</td></tr>
</table>
<p>クレジットカードなどの支払い情報は Apple が処理し、当方が取得・保存することはありません。当方はアクセス解析（Firebase Analytics 等）を使用していません。位置情報、連絡先、写真、マイク、カメラにはアクセスしません。</p>
<h2>3. 広告とトラッキング（ATT）</h2>
<p>本アプリは Google AdMob による広告（リワード広告・インタースティシャル広告）を表示します。初回起動時、iOS の「App Tracking Transparency」により、他社のアプリやWebサイトをまたいだトラッキングの許可を確認します。許可しない場合、IDFA は利用されず、興味に基づかない広告が表示されます。設定はいつでも iPhone の「設定 ＞ プライバシーとセキュリティ ＞ トラッキング」から変更できます。欧州経済領域・英国などでは、Google の同意管理（UMP）による同意画面が表示される場合があります。</p>
<p>「広告を永久にオフ」を購入すると、広告は表示されず、広告SDKの初期化やトラッキング許可の確認も行いません。</p>
<h2>4. 第三者提供</h2>
<p>当方は個人情報を販売しません。上記の処理者（Apple、Google）への委託および法令に基づく場合を除き、第三者に提供しません。各社の取り扱いは以下をご覧ください：<a href="{GL['goog']}">Google プライバシーポリシー</a>／<a href="{GL['fb']}">Firebase のプライバシーとセキュリティ</a>／<a href="{GL['ads']}">Google の広告での情報利用</a>／<a href="{GL['partners']}">AdMob 広告パートナー</a>／<a href="{GL['apple']}">Apple プライバシーポリシー</a>。Google のサーバーは日本国外にある場合があり、情報が国外で処理されることがあります。</p>
<h2>5. 保存期間と削除（アカウント削除）</h2>
<p>アカウント情報とクラウドセーブは、アカウントを削除するまで保存します。<b>アプリ内の「設定 ＞ アカウントを削除」</b>から、いつでもアカウントとクラウドセーブを完全に削除できます（本人確認のため再度サインインが必要です。Apple でサインインした場合は Apple の連携トークンも取り消します）。削除はただちに反映され、元に戻せません。端末内のセーブデータは「セーブデータを消去」またはアプリの削除で消去できます。アプリを利用できない場合は {M} までご連絡ください。</p>
<h2>6. 子どものプライバシー</h2>
<p>本アプリの年齢区分は 9+ ですが、13歳未満の子どもを主な対象としたものではありません。13歳未満の子どもの個人情報を故意に収集することはありません。保護者の方で削除をご希望の場合はご連絡ください。広告は一般向けの内容に制限（最大コンテンツレーティング PG）しています。</p>
<h2>7. 安全管理</h2>
<p>通信は暗号化（HTTPS/TLS）され、クラウドセーブは Firebase のセキュリティルールにより本人のみが読み書きできるよう制限しています。</p>
<h2>8. 改定</h2>
<p>本ポリシーを改定する場合は本ページで告知し、重要な変更はアプリ内などでもお知らせします。</p>
<h2>9. お問い合わせ</h2>
<p>{DEV}　メール：{M}</p>
</section>

<section data-l="zh">
<h1>隐私政策</h1>
<p class="meta">《{APP['zh']}》（以下简称“本游戏”）· 生效／最后更新日期：{DATE['zh']}</p>
<p>本游戏由个人开发者 {DEV}（以下简称“我们”）提供。我们重视你的隐私，并按照本政策处理信息。</p>
<h2>1. 不登录直接游玩</h2>
<p>无需注册账号。游戏进度、金币、道具、成就以及语言、声音设置等存档数据<b>只保存在你的设备上</b>，不会上传到我们的服务器。</p>
<h2>2. 我们处理的信息与用途</h2>
<table>
<tr><th>信息</th><th>何时获取</th><th>用途</th><th>提供方 / 处理方</th></tr>
<tr><td>账号信息：用户 ID（UID）、登录方式、电子邮箱（若在 Apple 登录时选择“隐藏邮件地址”则为中转地址）、显示名称（Google 登录时）</td><td>你主动使用“通过 Apple 登录”或“通过 Google 登录”时（可选）</td><td>识别账号、保存和恢复云存档</td><td>Apple、Google（Firebase Authentication）</td></tr>
<tr><td>云存档：游戏进度数据（层数、金币、道具、图鉴/成就、语言与声音设置）、保存时间、App 版本</td><td>登录状态下自动保存或手动保存时</td><td>换机、重装后继续游戏</td><td>Google（Cloud Firestore，东京区域 asia-northeast1）</td></tr>
<tr><td>广告相关信息：广告标识符 IDFA（<b>仅在你允许跟踪时</b>）、IP 地址、设备型号与系统版本、广告展示与点击情况等</td><td>展示广告时（购买「永久去广告」后不再启动广告 SDK）</td><td>投放广告、控制展示频率、效果统计、防作弊</td><td>Google（Google AdMob）及其广告合作伙伴</td></tr>
<tr><td>购买信息：商品 ID、购买／恢复结果</td><td>内购或恢复购买时</td><td>发放购买权益（免广告）</td><td>Apple（App Store）</td></tr>
</table>
<p>银行卡等支付信息由 Apple 处理，我们不会获取或保存。我们不使用任何统计分析服务（如 Firebase Analytics）。本游戏不访问你的位置、通讯录、照片、麦克风或相机。</p>
<h2>3. 广告与跟踪（ATT）</h2>
<p>本游戏通过 Google AdMob 展示激励视频广告和插屏广告。首次启动时，会通过 iOS 的“App 跟踪透明度”询问是否允许跨 App 和网站跟踪。若不允许，则不会使用 IDFA，只展示非个性化广告。你可以随时在 iPhone“设置 &gt; 隐私与安全性 &gt; 跟踪”中更改。在欧洲经济区、英国等地区，可能会显示 Google 同意管理（UMP）弹窗。</p>
<p>购买「永久去广告」后，游戏不会再展示广告，也不会初始化广告 SDK 或请求跟踪授权。</p>
<h2>4. 向第三方提供</h2>
<p>我们不会出售你的个人信息。除委托上述处理方（Apple、Google）及法律要求外，不会向第三方提供。各公司的处理方式请参阅：<a href="{GL['goog']}">Google 隐私权政策</a>／<a href="{GL['fb']}">Firebase 隐私与安全</a>／<a href="{GL['ads']}">Google 如何在广告中使用信息</a>／<a href="{GL['partners']}">AdMob 广告合作伙伴</a>／<a href="{GL['apple']}">Apple 隐私政策</a>。Google 的服务器可能位于日本以外，信息可能在境外处理。</p>
<h2>5. 保存期限与删除（删除账号）</h2>
<p>账号信息和云存档会一直保存到你删除账号为止。你可以随时在<b>游戏内“设置 &gt; 删除账号”</b>永久删除账号和云存档（为确认是本人操作，需要再登录验证一次；使用 Apple 登录的，还会同时撤销 Apple 的授权令牌）。删除立即生效且无法恢复。设备上的本地存档可通过“清除存档”或删除 App 来清除。如无法使用 App，请发邮件至 {M}。</p>
<h2>6. 儿童隐私</h2>
<p>本游戏年龄分级为 9+，但并非主要面向 13 岁以下儿童。我们不会有意收集 13 岁以下儿童的个人信息；如家长希望删除相关信息，请联系我们。广告内容限制为大众级别（最高内容分级 PG）。</p>
<h2>7. 信息安全</h2>
<p>所有通信均经过加密（HTTPS/TLS）；云存档通过 Firebase 安全规则限制为仅账号本人可读写。</p>
<h2>8. 政策变更</h2>
<p>如本政策有更新，将在本页面公布；重要变更也会在游戏内等方式告知。</p>
<h2>9. 联系我们</h2>
<p>{DEV}　邮箱：{M}</p>
</section>

<section data-l="en">
<h1>Privacy Policy</h1>
<p class="meta">{APP['en']} (the “App”) · Effective / last updated: {DATE['en']}</p>
<p>The App is provided by independent developer {DEV} (“we”, “us”). We respect your privacy and handle information as described in this policy.</p>
<h2>1. Playing without signing in</h2>
<p>No account is required. Your progress, coins, items, achievements and settings (language, sound) are stored <b>only on your device</b> and are not sent to our servers.</p>
<h2>2. Information we process and why</h2>
<table>
<tr><th>Information</th><th>When</th><th>Purpose</th><th>Provider / processor</th></tr>
<tr><td>Account data: user ID (UID), sign-in method, email address (a relay address if you choose “Hide My Email” with Apple), display name (Google)</td><td>When you choose “Sign in with Apple” or “Sign in with Google” (optional)</td><td>Identify your account; save and restore your cloud save</td><td>Apple, Google (Firebase Authentication)</td></tr>
<tr><td>Cloud save: game progress (floor, coins, items, collection/achievements, language and sound settings), save time, app version</td><td>Automatic or manual saves while signed in</td><td>Continue on a new phone or after reinstalling</td><td>Google (Cloud Firestore, Tokyo region asia-northeast1)</td></tr>
<tr><td>Advertising data: advertising identifier (IDFA, <b>only if you allow tracking</b>), IP address, device model and OS, ad impressions and clicks</td><td>When ads are shown (the ad SDK is not started for owners of “Remove Ads Forever”)</td><td>Serve ads, frequency capping, measurement, fraud prevention</td><td>Google (Google AdMob) and its ad partners</td></tr>
<tr><td>Purchase data: product ID, purchase / restore result</td><td>In-app purchase or Restore Purchases</td><td>Deliver what you bought (no ads)</td><td>Apple (App Store)</td></tr>
</table>
<p>Payment details are processed by Apple; we never receive or store them. We do not use analytics services (e.g. Firebase Analytics). The App does not access your location, contacts, photos, microphone or camera.</p>
<h2>3. Ads and tracking (ATT)</h2>
<p>The App shows rewarded and interstitial ads from Google AdMob. On first launch, iOS App Tracking Transparency asks whether you allow tracking across other companies’ apps and websites. If you decline, the IDFA is not used and you will see non-personalized ads. You can change this anytime in iPhone Settings &gt; Privacy &amp; Security &gt; Tracking. In the EEA, UK and similar regions a Google (UMP) consent form may be shown.</p>
<p>If you purchase “Remove Ads Forever”, no ads are shown and the App neither starts the ad SDK nor asks for tracking permission.</p>
<h2>4. Sharing</h2>
<p>We do not sell personal information. We share it only with the processors above (Apple, Google) or when required by law. See: <a href="{GL['goog']}">Google Privacy Policy</a> / <a href="{GL['fb']}">Firebase privacy &amp; security</a> / <a href="{GL['ads']}">How Google uses information in ads</a> / <a href="{GL['partners']}">AdMob ad partners</a> / <a href="{GL['apple']}">Apple Privacy Policy</a>. Google may process data on servers outside Japan.</p>
<h2>5. Retention and deletion (Delete Account)</h2>
<p>Account data and your cloud save are kept until you delete your account. You can permanently delete your account and cloud save at any time <b>in the App: Settings &gt; Delete Account</b> (you will be asked to sign in once more to confirm; for Sign in with Apple we also revoke the Apple token). Deletion takes effect immediately and cannot be undone. Local data on your device can be removed with “Delete Save Data” in Settings or by deleting the App. If you cannot use the App, email {M}.</p>
<h2>6. Children’s privacy</h2>
<p>The App is rated 9+ but is not directed primarily to children under 13. We do not knowingly collect personal information from children under 13; parents may contact us to request deletion. Ads are limited to general-audience content (max content rating PG).</p>
<h2>7. Security</h2>
<p>All traffic is encrypted (HTTPS/TLS). Firebase security rules allow only the signed-in owner to read or write their cloud save.</p>
<h2>8. Changes</h2>
<p>We will post updates on this page and announce material changes in the App or by other means.</p>
<h2>9. Contact</h2>
<p>{DEV} — Email: {M}</p>
</section>
'''
page('privacy.html', {'ja': f'プライバシーポリシー｜{APP["ja"]}', 'zh': f'隐私政策｜{APP["zh"]}', 'en': f'Privacy Policy | {APP["en"]}'}, privacy)

# ---------------------------------------------------------------- terms
EULA = 'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/'
REFUND = 'https://reportaproblem.apple.com/'
terms = f'''
<section data-l="ja">
<h1>利用規約</h1>
<p class="meta">「{APP['ja']}」・制定日／最終更新日：{DATE['ja']}</p>
<p>本規約は、{DEV}（以下「当方」）が提供する「{APP['ja']}」（以下「本アプリ」）の利用条件を定めるものです。本アプリをダウンロードまたは利用した時点で、本規約および<a href="privacy.html" data-keep-lang>プライバシーポリシー</a>に同意したものとみなします。</p>
<h2>1. Apple の標準使用許諾契約（EULA）</h2>
<p>本アプリの使用許諾には、Apple の<a href="{EULA}">標準使用許諾契約（Licensed Application End User License Agreement）</a>が適用されます。本規約は同契約を補足するもので、両者が矛盾する場合は同契約が優先します。本アプリに関するサポートや保証の責任は当方にあり、Apple にはありません。</p>
<h2>2. アカウント</h2>
<p>サインイン（Apple／Google）は任意で、クラウドセーブのためにのみ使用します。アカウントはアプリ内「設定 ＞ アカウントを削除」でいつでも削除できます。</p>
<h2>3. ゲーム内コイン・アイテム</h2>
<p>ゲーム内のコイン・アイテム等はゲーム内でのみ使えるもので、金銭的価値はなく、換金・譲渡・払い戻しはできません。</p>
<h2>4. アプリ内課金「広告を永久にオフ」</h2>
<ul>
<li>種類：非消耗型（買い切り）。価格：日本の App Store で ¥1,500（税込）。地域により価格・通貨は App Store の表示に従います。</li>
<li>内容：ゲーム内の広告（復活・ボーナス階の前・数プレイごとの広告）がすべて表示されなくなり、毎日メールボックスにコインが届きます。</li>
<li>購入は Apple ID に紐づきます。再インストールや機種変更の際は、同じ Apple ID で「設定 ＞ 購入を復元」から無料で復元できます。</li>
<li>決済・返金は Apple が取り扱います。返金のご希望は <a href="{REFUND}">reportaproblem.apple.com</a> から Apple へ申請してください。</li>
</ul>
<h2>5. 広告</h2>
<p>未購入の場合、本アプリには Google AdMob の広告が表示されます。広告の在庫は通信環境や配信状況により異なり、常に表示されることを保証するものではありません。広告を表示できない場合でも、復活などの報酬が失われることがないよう配慮しています。</p>
<h2>6. セーブデータ</h2>
<p>セーブデータは端末内に保存され、サインイン中はクラウドにもバックアップされます。アプリの削除、端末の故障・紛失、サインアウト中のデータ消去、セーブコードの紛失などによるデータの消失について、当方は故意または重過失がある場合を除き責任を負いません。</p>
<h2>7. 禁止事項</h2>
<p>不正ツール・改造・セーブデータの改ざん・不具合の悪用によるコインや購入特典の不正取得、リバースエンジニアリング、他者の権利を侵害する行為、法令に違反する行為を禁止します。</p>
<h2>8. 免責・変更・終了</h2>
<p>当方は、法令で認められる範囲で、本アプリの内容を変更し、提供を中断・終了することがあります。本アプリは現状有姿で提供され、当方の責任は、故意または重過失がある場合を除き、お客様が本アプリに支払った金額を上限とします。消費者契約法その他の強行法規が適用される場合はそれに従います。</p>
<h2>9. 準拠法・管轄</h2>
<p>本規約は日本法に準拠し、本アプリに関する紛争は東京地方裁判所を第一審の専属的合意管轄裁判所とします。</p>
<h2>10. お問い合わせ</h2>
<p>{M}</p>
</section>

<section data-l="zh">
<h1>使用条款</h1>
<p class="meta">《{APP['zh']}》· 生效／最后更新日期：{DATE['zh']}</p>
<p>本条款规定了你使用 {DEV}（以下简称“我们”）提供的《{APP['zh']}》（以下简称“本游戏”）的条件。下载或使用本游戏，即表示你同意本条款及<a href="privacy.html" data-keep-lang>隐私政策</a>。</p>
<h2>1. Apple 标准最终用户许可协议（EULA）</h2>
<p>本游戏的使用许可适用 Apple 的<a href="{EULA}">标准许可应用程序最终用户许可协议（Standard EULA）</a>。本条款是对该协议的补充，两者冲突时以该协议为准。本游戏的支持与保证由我们负责，而非 Apple。</p>
<h2>2. 账号</h2>
<p>登录（Apple／Google）是可选的，仅用于云存档。你可以随时在游戏内“设置 &gt; 删除账号”删除账号。</p>
<h2>3. 游戏内金币与道具</h2>
<p>金币、道具等仅可在游戏内使用，不具有现实货币价值，不可兑换现金、转让或退款。</p>
<h2>4. 内购「永久去广告」</h2>
<ul>
<li>类型：非消耗型（一次买断）。价格：日本 App Store ¥1,500（含税）；其他地区的价格和币种以 App Store 显示为准。</li>
<li>内容：游戏内所有广告（复活、进入奖励关前、几局之间的广告）均不再出现，并且每天邮箱赠送金币。</li>
<li>购买与 Apple ID 绑定。重装或换机后，用同一 Apple ID 在“设置 &gt; 恢复购买”即可免费恢复。</li>
<li>支付与退款由 Apple 处理。如需退款，请通过 <a href="{REFUND}">reportaproblem.apple.com</a> 向 Apple 申请。</li>
</ul>
<h2>5. 广告</h2>
<p>未购买时，本游戏会展示 Google AdMob 广告。广告是否可用取决于网络和广告供应情况，无法保证每次都有广告；广告无法播放时，我们会尽量保证你不会因此失去复活等奖励。</p>
<h2>6. 存档</h2>
<p>存档保存在你的设备上，登录状态下还会备份到云端。因删除 App、设备损坏或丢失、未登录状态下清除数据、存档码遗失等造成的数据丢失，除我们存在故意或重大过失外，我们不承担责任。</p>
<h2>7. 禁止行为</h2>
<p>禁止使用外挂、修改、篡改存档或利用漏洞不正当获取金币或购买权益；禁止反向工程、侵犯他人权利或违反法律法规的行为。</p>
<h2>8. 免责、变更与终止</h2>
<p>在法律允许的范围内，我们可能变更游戏内容，或中断、终止提供本游戏。本游戏按现状提供；除故意或重大过失外，我们的责任以你为本游戏支付的金额为上限。适用强制性消费者保护法律的，以该法律为准。</p>
<h2>9. 适用法律与管辖</h2>
<p>本条款适用日本法律；与本游戏相关的争议以东京地方法院为第一审专属协议管辖法院。</p>
<h2>10. 联系我们</h2>
<p>{M}</p>
</section>

<section data-l="en">
<h1>Terms of Use</h1>
<p class="meta">{APP['en']} · Effective / last updated: {DATE['en']}</p>
<p>These Terms govern your use of {APP['en']} (the “App”) provided by {DEV} (“we”, “us”). By downloading or using the App you agree to these Terms and our <a href="privacy.html" data-keep-lang>Privacy Policy</a>.</p>
<h2>1. Apple Standard EULA</h2>
<p>Your license to the App is governed by Apple’s <a href="{EULA}">Licensed Application End User License Agreement (Standard EULA)</a>. These Terms supplement it; if they conflict, the Standard EULA prevails. We, not Apple, are responsible for the App and its support and warranties.</p>
<h2>2. Accounts</h2>
<p>Signing in (Apple / Google) is optional and used only for cloud saves. You can delete your account anytime in Settings &gt; Delete Account.</p>
<h2>3. In-game coins and items</h2>
<p>Coins and items can be used only in the App, have no monetary value, and cannot be exchanged for cash, transferred or refunded.</p>
<h2>4. In-app purchase “Remove Ads Forever”</h2>
<ul>
<li>Type: non-consumable (one-time purchase). Price: ¥1,500 (tax incl.) on the Japanese App Store; other regions use the price and currency shown by the App Store.</li>
<li>What you get: every in-game ad (revive, before bonus floors, between runs) is removed, and coins arrive in your mailbox every day.</li>
<li>The purchase is tied to your Apple ID. After reinstalling or switching phones, use Settings &gt; Restore Purchases with the same Apple ID to restore it for free.</li>
<li>Payments and refunds are handled by Apple. To request a refund, visit <a href="{REFUND}">reportaproblem.apple.com</a>.</li>
</ul>
<h2>5. Ads</h2>
<p>Without the purchase, the App shows Google AdMob ads. Ad availability depends on network conditions and ad supply and is not guaranteed; if an ad cannot be shown we try to make sure you do not lose rewards such as a revive.</p>
<h2>6. Save data</h2>
<p>Save data is stored on your device and, while signed in, backed up to the cloud. Except in cases of our intent or gross negligence, we are not liable for data lost because the App was deleted, a device was damaged or lost, data was cleared while signed out, or a save code was lost.</p>
<h2>7. Prohibited conduct</h2>
<p>Do not use cheats, mods, save-data tampering or exploits to obtain coins or purchase benefits; do not reverse-engineer the App, infringe others’ rights or break the law.</p>
<h2>8. Disclaimer, changes and termination</h2>
<p>To the extent permitted by law we may change, suspend or discontinue the App. The App is provided “as is”; except for intent or gross negligence our liability is limited to the amount you paid for the App. Mandatory consumer-protection laws apply where applicable.</p>
<h2>9. Governing law</h2>
<p>These Terms are governed by the laws of Japan; the Tokyo District Court has exclusive jurisdiction in the first instance.</p>
<h2>10. Contact</h2>
<p>{M}</p>
</section>
'''
page('terms.html', {'ja': f'利用規約｜{APP["ja"]}', 'zh': f'使用条款｜{APP["zh"]}', 'en': f'Terms of Use | {APP["en"]}'}, terms)

# ---------------------------------------------------------------- support
support = f'''
<section data-l="ja">
<h1>サポート・よくある質問</h1>
<p class="meta">「{APP['ja']}」</p>
<div class="note">お問い合わせ：{M}<br>端末名・iOS のバージョン・内容（スクリーンショットがあれば添付）をお送りください。通常 3 営業日以内に返信します。</div>
<h2>購入の復元</h2>
<details open><summary>「広告を永久にオフ」を復元したい</summary><ol><li>購入したときと同じ Apple ID で App Store にサインインします。</li><li>ゲームの「設定（⚙）」を開きます。</li><li>「購入」の「購入を復元」をタップします。</li></ol><p>「復元しました」と表示されれば完了です。見つからない場合は Apple ID が同じか確認し、通信環境のよい場所で再度お試しください。</p></details>
<details><summary>返金したい</summary><p>決済は Apple が取り扱っているため、<a href="{REFUND}">reportaproblem.apple.com</a> から Apple に申請してください。</p></details>
<h2>クラウドセーブ</h2>
<details open><summary>機種変更しても続きから遊びたい</summary><ol><li>古い端末で「設定 ＞ アカウントとクラウドセーブ」から Apple または Google でサインインします（以後は自動で保存されます）。念のため「今すぐクラウドに保存」をタップします。</li><li>新しい端末で同じ方法・同じアカウントでサインインします。</li><li>「クラウドセーブがあります」と表示されたら「クラウドを使う」を選びます。あとから「クラウドから読みこむ」でも読みこめます。</li></ol></details>
<details><summary>サインインしないで引き継ぐ</summary><p>「設定 ＞ セーブデータ」でセーブコードを書き出し、新しい端末で読みこめます。</p></details>
<h2>アカウントの削除</h2>
<details open><summary>アカウントとクラウドセーブを削除したい</summary><ol><li>「設定」を開き、サインインした状態で一番下の「アカウントを削除」をタップします。</li><li>2回の確認のあと、本人確認のためもう一度 Apple／Google でサインインします。</li><li>アカウント（Firebase Authentication）とクラウドセーブ（users/あなたのID）が完全に削除されます。Apple でサインインしていた場合は Apple の連携も解除されます。</li></ol><p>端末内の進行状況と購入済みの「広告を永久にオフ」は残ります。アプリが使えない場合は、アカウントのメールアドレスを添えて {M} までご依頼ください。</p></details>
<h2>広告・その他</h2>
<details><summary>トラッキング（ATT）の許可を変えたい</summary><p>iPhone の「設定 ＞ プライバシーとセキュリティ ＞ トラッキング」で変更できます。許可しなくてもゲーム内容は変わりません。</p></details>
<details><summary>言語を変えたい</summary><p>「設定 ＞ 言語」で 日本語／简体中文／English を選べます。</p></details>
<details><summary>音が鳴らない</summary><p>「設定」で音楽・効果音がオンか、iPhone の消音スイッチがオフかをご確認ください。</p></details>
</section>

<section data-l="zh">
<h1>帮助与常见问题</h1>
<p class="meta">《{APP['zh']}》</p>
<div class="note">联系我们：{M}<br>请写明设备型号、iOS 版本和问题描述（如有截图请附上），我们通常会在 3 个工作日内回复。</div>
<h2>恢复购买</h2>
<details open><summary>如何恢复「永久去广告」？</summary><ol><li>在 App Store 登录购买时使用的同一个 Apple ID。</li><li>打开游戏“设置（⚙）”。</li><li>在“购买”中点击“恢复购买”。</li></ol><p>提示“已恢复”即完成。若提示未找到，请确认 Apple ID 相同，并在网络良好的环境下重试。</p></details>
<details><summary>如何申请退款？</summary><p>付款由 Apple 处理，请前往 <a href="{REFUND}">reportaproblem.apple.com</a> 向 Apple 申请。</p></details>
<h2>云存档</h2>
<details open><summary>换手机后怎样继续之前的进度？</summary><ol><li>在旧手机“设置 &gt; 账号与云存档”中用 Apple 或 Google 登录（之后会自动保存）。为保险起见，再点一次“立即保存到云端”。</li><li>在新手机上用同样的方式、同一个账号登录。</li><li>出现“发现云端存档”时选择“使用云端存档”。之后也可以随时点“从云端读取存档”。</li></ol></details>
<details><summary>不登录也能转移存档吗？</summary><p>可以。在“设置 &gt; 存档”导出存档码，在新手机导入即可。</p></details>
<h2>删除账号</h2>
<details open><summary>如何删除账号和云存档？</summary><ol><li>在登录状态下打开“设置”，点击最下方的“删除账号”。</li><li>经过两次确认后，需要再用 Apple／Google 登录验证一次。</li><li>你的账号（Firebase Authentication）和云存档（users/你的ID）将被永久删除；使用 Apple 登录的，还会同时解除与 Apple 的关联。</li></ol><p>本机上的进度和已购买的「永久去广告」会保留。如无法使用 App，请将账号邮箱发送至 {M} 申请删除。</p></details>
<h2>广告与其他</h2>
<details><summary>如何更改跟踪（ATT）授权？</summary><p>在 iPhone“设置 &gt; 隐私与安全性 &gt; 跟踪”中更改。不允许也不影响游戏内容。</p></details>
<details><summary>如何切换语言？</summary><p>在“设置 &gt; 语言”中选择 日本語／简体中文／English。</p></details>
<details><summary>没有声音？</summary><p>请确认“设置”中音乐、音效已打开，并且 iPhone 静音开关处于关闭状态。</p></details>
</section>

<section data-l="en">
<h1>Support &amp; FAQ</h1>
<p class="meta">{APP['en']}</p>
<div class="note">Contact: {M}<br>Please include your device model, iOS version and a description (screenshots help). We usually reply within 3 business days.</div>
<h2>Restore purchases</h2>
<details open><summary>How do I restore “Remove Ads Forever”?</summary><ol><li>Sign in to the App Store with the same Apple ID you used to buy it.</li><li>Open the game’s Settings (⚙).</li><li>Under “Purchases”, tap “Restore Purchases”.</li></ol><p>You will see “restored” when it is done. If nothing is found, check that the Apple ID is the same and try again on a good connection.</p></details>
<details><summary>How do I get a refund?</summary><p>Payments are handled by Apple. Please request a refund at <a href="{REFUND}">reportaproblem.apple.com</a>.</p></details>
<h2>Cloud save</h2>
<details open><summary>How do I continue on a new phone?</summary><ol><li>On your old phone, sign in with Apple or Google in Settings &gt; Account &amp; Cloud Save (saves happen automatically after that). Tap “Save to Cloud Now” to be safe.</li><li>On the new phone, sign in the same way with the same account.</li><li>When “Cloud save found” appears, choose “Use cloud save”. You can also use “Load from Cloud” at any time.</li></ol></details>
<details><summary>Can I transfer without signing in?</summary><p>Yes. Export a save code in Settings &gt; Save Data and import it on the new phone.</p></details>
<h2>Delete account</h2>
<details open><summary>How do I delete my account and cloud save?</summary><ol><li>While signed in, open Settings and tap “Delete Account” at the bottom.</li><li>After two confirmations, sign in with Apple / Google once more to verify it’s you.</li><li>Your account (Firebase Authentication) and cloud save (users/your-ID) are permanently deleted; for Sign in with Apple, the link to Apple is revoked too.</li></ol><p>Progress on this device and your “Remove Ads Forever” purchase are kept. If you cannot use the App, email {M} with your account email to request deletion.</p></details>
<h2>Ads &amp; other</h2>
<details><summary>How do I change tracking (ATT) permission?</summary><p>iPhone Settings &gt; Privacy &amp; Security &gt; Tracking. The game plays the same either way.</p></details>
<details><summary>How do I change the language?</summary><p>Settings &gt; Language: 日本語 / 简体中文 / English.</p></details>
<details><summary>No sound?</summary><p>Check that Music / Sound FX are on in Settings and that your iPhone’s silent switch is off.</p></details>
</section>
'''
page('support.html', {'ja': f'サポート｜{APP["ja"]}', 'zh': f'帮助与支持｜{APP["zh"]}', 'en': f'Support | {APP["en"]}'}, support)
print('docs written:', sorted(os.listdir(ROOT)))
