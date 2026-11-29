# 宵禁楼 / Curfew Tower · Night Shrine — iOS (Capacitor 8)

Separate app from にゃんにゃん宝さがし (repo root). Nothing here touches the root project.

- Bundle ID `com.fhao.xiaojinlou` (fallback `com.fhao.yashoujinja` if taken), team 8J37HUKTD9, portrait only
- `www/index.html` = built game (from `/workspace/xiaojinlou-ios/tools/build_game.py`), `www/native-bridge.js` = StoreKit 2 / AdMob / Game Center
- `ios/App/App/StoreKitPlugin.swift` = `NativeStoreKit` (3 non-consumables) + `NativeGameCenter`
- CI: `.github/workflows/xiaojinlou-testflight.yml` (manual, or tag `xjl-v*`)
- Legal pages: `docs/xiaojinlou/{privacy,terms,support}.html` → https://fhao416155-alt.github.io/xiaojinlou/

| What | ID |
|---|---|
| IAP 永久免广告 ¥1,000 (non-consumable) | `com.fhao.xiaojinlou.noads` |
| IAP 夏祭·浴衣 ¥480 (non-consumable) | `com.fhao.xiaojinlou.skin_yukata` |
| IAP 狐面·夜行 ¥480 (non-consumable) | `com.fhao.xiaojinlou.skin_fox` |
| Leaderboard 最长存活 (Elapsed Time – to the second, High→Low) | `xiaojinlou.longest_survival` |
| AdMob rewarded / interstitial | production units in `www/native-bridge.js` (`CFG.admob`) + `GADApplicationIdentifier` `ca-app-pub-4639269024657899~8349657404` in Info.plist. TestFlight / Xcode still use Google test ads. |

Local test: `PW=/tmp/pw/node_modules/playwright node scripts/test-web.mjs`
