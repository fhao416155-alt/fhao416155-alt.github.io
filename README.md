# にゃんにゃん宝さがし / 喵喵寻宝记 / Meow Treasure Hunt — iOS app

Capacitor 8 (Swift Package Manager) wrapper around the finished web game, plus the public legal/support site.

| Path | What |
|---|---|
| `www/index.html` | the game, copied verbatim from `../v3/index.html` + one `<script src="native-bridge.js">` tag (`npm run sync:web`) |
| `www/native-bridge.js` | hooks the game to AdMob, StoreKit 2, Firebase Auth/Firestore; adds Account / Restore / Delete UI to Settings |
| `ios/App/App/StoreKitPlugin.swift` | in-app StoreKit 2 Capacitor plugin (`NativeStoreKit`) |
| `ios/App/App/MainViewController.swift` | registers the plugin (`bridge.registerPluginInstance`), portrait, no bounce |
| `ios/App/App/Info.plist`, `*.lproj/InfoPlist.strings`, `App.entitlements`, `GoogleService-Info.plist` | app config |
| `docs/` | GitHub Pages site: `index`, `privacy`, `terms`, `support` (ja / zh / en) + `app-ads.txt` (`python3 scripts/build-docs.py`) |
| `.github/workflows/ios-testflight.yml` | macOS-15 + Xcode 26 → archive → upload to TestFlight (App Store Connect API key) |
| `.github/workflows/pages.yml` | deploy `docs/` to GitHub Pages |
| `scripts/test-web.mjs` | headless Playwright self-test (web fallback + mocked native plugins) |
| `CI_SETUP.md` | step-by-step setup for the owner (Chinese) |

IDs: bundle `com.fhao.meowtreasurehunt`, team `8J37HUKTD9`, IAP `com.fhao.meowtreasurehunt.noads`,
AdMob app `ca-app-pub-4639269024657899~1113436267`, Firebase project `meow-treasure-hunt`.
