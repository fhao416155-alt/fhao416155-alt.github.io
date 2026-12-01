# 《喵喵寻宝记》iOS 云端打包 & 上架 — 你需要做的事（最少步骤）

> 代码、网页、打包流程都已经做好了。你没有 Mac 也没关系：GitHub 的云端 Mac 会自动编译并上传到 TestFlight。
> 下面只有 **5 步**，每步都是在网页上点一点。

---

## 第 1 步：建一个 GitHub 仓库（2 分钟）

1. 登录 / 注册 <https://github.com>（记住你的 **用户名**，下面用 `你的用户名` 表示）。
2. 右上角 **＋ → New repository**：
   - **Repository name** 填：`你的用户名.github.io`（例如用户名是 `fhao416155`，就填 `fhao416155.github.io`）
   - 选 **Public（公开）**
   - 点 **Create repository**

> 为什么推荐这样建？
> - 网页地址会是 `https://你的用户名.github.io/`，`app-ads.txt` 正好在网站根目录，AdMob 才能验证（放在子目录 AdMob 读不到）。
> - 公开仓库的云端 Mac 打包 **完全免费、不限分钟**；私有仓库免费额度只够每月约 8～10 次打包，而且私有仓库开网页需要付费账号。
> - 代价：代码是公开可见的（游戏本来就是网页版，`GoogleService-Info.plist` 里的 Firebase 钥匙本来就是公开型的，安全靠 Firestore 规则保护，你已经设置好了）。
> - 如果你坚持要私有：建私有仓库放代码，另建一个公开的 `你的用户名.github.io` 仓库只放 `docs/` 里的文件即可。

## 第 2 步：把代码放进仓库

**最省事：让我来推送。** 在聊天里说「连接 GitHub」，按提示授权后，我会把 `/workspace/wabao/ios-app/` 整个推送到你的新仓库（`node_modules` 等临时文件会自动排除）。

（自己上传也行：仓库页面 **Add file → Upload files**，把 `ios-app` 文件夹里的内容拖进去；注意必须包含隐藏文件夹 `.github`。）

## 第 3 步：打开网页（隐私政策 / 条款 / 支持页 / app-ads.txt）

1. 仓库 → **Settings → Pages** → **Build and deployment → Source** 选 **GitHub Actions**。
2. 仓库 → **Actions** → 左边选 **Deploy docs to GitHub Pages** → **Run workflow**。
3. 1～2 分钟后这些网址就能打开了：

| 用途（填到 App Store Connect） | 网址 |
|---|---|
| 隐私政策网址 Privacy Policy URL | `https://你的用户名.github.io/privacy.html` |
| 技术支持网址 Support URL | `https://你的用户名.github.io/support.html` |
| 营销网址 Marketing URL（**AdMob 靠它找 app-ads.txt，一定要填**） | `https://你的用户名.github.io/` |
| （自动）app-ads.txt | `https://你的用户名.github.io/app-ads.txt` |
| 使用条款（写进 App 描述最后一行即可） | `https://你的用户名.github.io/terms.html` |

> 游戏里「设置 → 隐私政策 / 使用条款 / 帮助与支持」的链接会在云端打包时**自动**指向这些网址，不用改代码。

## 第 4 步：生成 App Store Connect API 密钥，存进 GitHub（5 分钟）

1. 打开 <https://appstoreconnect.apple.com/access/integrations/api> （**用户和访问 → 集成 → App Store Connect API**）。
   第一次需要点 **申请访问权限 / Request Access** 并同意。
2. 选 **团队密钥（Team Keys）** → 点 **＋ / 生成 API 密钥**：
   - 名称：`GitHub CI`
   - 访问权限：**管理（Admin）** ← 必须是 Admin，云端才能自动创建签名证书和描述文件
3. 生成后记下：
   - **Issuer ID**（列表上方的一串 UUID）
   - **密钥 ID / Key ID**（10 位，例如 `2X9R4HXF34`）
   - 点 **下载 API 密钥** 得到 `AuthKey_XXXXXXXXXX.p8`（**只能下载一次**，保存好）
4. 回到 GitHub 仓库 → **Settings → Secrets and variables → Actions → New repository secret**，建 3 个：

| Name | Secret（值） |
|---|---|
| `ASC_KEY_ID` | 密钥 ID（10 位） |
| `ASC_ISSUER_ID` | Issuer ID（UUID） |
| `ASC_KEY_P8` | 用记事本打开 `.p8` 文件，**全部内容**复制粘贴（含 `-----BEGIN PRIVATE KEY-----` 和 `-----END PRIVATE KEY-----`） |

> 这 3 个值只有 GitHub 云端能用，任何人（包括我）都看不到。不要把 `.p8` 发到聊天里。

## 第 5 步：一键打包上传 TestFlight

1. 仓库 → **Actions** → **iOS → TestFlight** → **Run workflow**（版本号留空 = 1.0.1）。
2. 等 20～40 分钟（第一次要下载 Firebase / AdMob 等组件，会久一点）。绿色 ✅ 就是已上传。
3. 再等 5～30 分钟苹果处理完，App Store Connect → **TestFlight** 就能看到这个构建版本：
   - 第一次会问「出口合规」——已在代码里声明不使用加密（`ITSAppUsesNonExemptEncryption = NO`），一般会自动跳过。
   - **内部测试**里把你自己的 Apple ID 加进测试员 → iPhone 装 **TestFlight** App → 安装游戏。
4. 在 iPhone 上实测（TestFlight 里的内购是**沙盒免费**的，不会真扣钱；广告会自动显示 Google 的「测试广告」，不用担心误点自己的真广告被封号）：
   - [ ] 声音 / 竖屏 / 刘海屏显示正常
   - [ ] 首次打开弹出「允许跟踪」询问
   - [ ] 复活、进奖励关能看激励视频；每 3 局有插屏广告
   - [ ] 商店里「永久去广告」显示 ¥1,500，能购买；删掉重装后「设置 → 恢复购买」能恢复
   - [ ] 设置里 Apple 登录 / Google 登录 → 「立即保存到云端」→ 换设备或删掉重装再登录能读回
   - [ ] 「删除账号」两次确认后能删除
   - [ ] 截一张「永久去广告」购买弹窗的图（内购审核要用）
   - [ ] 好评弹窗：TestFlight 里**不会出现**（苹果限制）。要看弹窗本身，用 Xcode 开发构建（开发模式下通常每次都会弹出）。正式版上架后，安装日的第二天打完一局（或回到标题）会请求一次；每个版本本地只请求一次，苹果每年大约最多真正弹出 3 次。

以后每次想出新版本：再点一次 **Run workflow**（构建号自动 +1；想改版本号就在输入框填 `1.0.1` 之类）。

---

## 附：提交审核时 App Store Connect 里要填的东西（我会一步步带你）

- **App 隐私（营养标签）** 参考回答：
  - 用于追踪你的数据：**设备 ID**（第三方广告）、**产品交互 / 广告数据**（第三方广告）——来自 AdMob，仅在玩家允许跟踪时
  - 与你关联的数据：**电子邮件地址**、**用户 ID**、**游戏内容（游戏进度）**——用途：App 功能（仅登录玩家的云存档）
  - 未与你关联的数据：**粗略位置**（IP 推算）、**诊断数据**——第三方广告（AdMob SDK）
- **App 审核信息 → 备注**：写明「登录是可选的；设置 → 账号与云存档 可使用 Apple / Google 登录；删除账号在设置最下方；恢复购买在设置 → 购买」。
- **版本页 → App 内购买项目**：勾选「永久去广告」随第一个版本一起提交。
- 年龄分级：9+（已按此设置广告内容上限 PG）。

## 附：以后更新游戏内容

游戏本体 `/workspace/wabao/v3/index.html` 更新后，运行：

```bash
cd /workspace/wabao/ios-app
npm run sync:web      # 复制最新游戏 + 自动挂上 native-bridge.js
npm run test:web      # 无头浏览器自检（0 报错才算过）
```

再把改动推到 GitHub，点 Run workflow 即可。
