# ぽらねこ旅 订阅 / 邀请 — 还缺什么

App 侧已按喵喵爱记账同样规则接好。下面这些要在苹果后台 / 服务器做完，奖励才能真正发出。

## 已完成（App）
- 商品 ID：`com.fhao.poranekotabi.premium.monthly`（**不是** voiceledger 的商品）
- StoreKit 2 购买 / 恢复 / 管理订阅 / 介绍优惠（3 天试用 → 自动续费）
- 试用结束且无有效订阅：已保存的手帐/车票/足迹还能看；拍照、新增手帐、车票、想去清单会弹出付费墙
- 铃铛 → 通知/设置：订阅区块 + 邀请区块
- 开始试用的说明文案含「同意条款 + 试用结束后自动续费」；真正扣费由苹果订阅完成
- 邀请：`PoranekoInviteConfig.baseURL` 为空、`purchaseEnabled = false`；不会在本地白送免费月；领取按钮走「近日公开」

## 苹果 App Store Connect 还缺
1. 为本 App（`com.fhao.poranekotabi`）创建自动续期订阅：`com.fhao.poranekotabi.premium.monthly`，日本 ¥200 / 月
2. 介绍优惠：3 天免费试用（FREE_TRIAL），与喵喵爱记账相同
3. （邀请用）促销优惠 `invite_1m_free`：ONE_MONTH / FREE_TRIAL / 1 期
4. 生成「App 内购买项目密钥」.p8（IAP key，不是 ASC API key），保存 Key ID
5. 订阅 + 促销优惠提审通过后，才能在沙盒/TestFlight 真买

## 邀请服务器还缺
- 不要复用 `voiceledger-invite` 的商品 ID / bundle
- 需单独部署一份 Cloudflare Worker（可复制 `/workspace/voice_ledger_ios/invite_server`），改 bundleId / productId 为ぽらねこ旅
- 配置 D1、`IAP_KEY_P8` / `IAP_KEY_ID` secret、App Store Server Notifications V2
- App 里再设：`PoranekoInviteConfig.baseURL = "https://….workers.dev"`，验通后再把 `purchaseEnabled = true`

## 本地模拟器
- `PoranekoTabi/Resources/Products.storekit` 已挂到 scheme，便于模拟器看到价格和试用
