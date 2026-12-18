# ぽらねこ旅 / 喵拍旅账

Offline Japanese travel photo journal for iPhone. Photos, stickers, the prefecture stamp book, and the six color themes stay on the device. There is no server and no model API.

- SwiftUI, iOS 16 and later
- Japanese and Simplified Chinese
- Bundle `com.fhao.poranekotabi`, widget `com.fhao.poranekotabi.widget`
- App Group `group.com.fhao.poranekotabi`

## Themes

Home → palette button opens 着せ替え / 换肤.

- ガーリー / 女生向: さくらスイーツ, ゆめかわラベンダー, いちごミルク
- ボーイ / 男生向: ぽかぽか和風 (default), まっちゃの森, よぞらネイビー
- じぶんの写真背景 / 自选照片背景: a library or journal photo, with blur and veil, and frosted cards

`Shared/Resources/themes.json` (v3) names each skin's full-screen background, costumed cat, and avatar, plus the color tokens. The same file is embedded in code, so a partial drop-in still leaves every skin working. The active id is stored in the App Group and the widget reloads from it. See `ASSETS_MANIFEST.md`.

## Generate and run

```sh
brew install xcodegen
xcodegen generate
xcodebuild -scheme PoranekoTabi -destination 'platform=iOS Simulator,name=iPhone 16' test
```

GitHub Actions (`.github/workflows/ios-build.yml`) on `macos-15` generates the project and runs the unit tests on the first available iPhone simulator. A second job boots an iPhone 16 simulator with `-UITEST_DEMO_DATA`, walks Home, the 47-prefecture map, the cat, the theme picker, and a Polaroid detail and editor, then uploads the PNGs as `ios-simulator-screenshots`. `workflow_dispatch` is enabled. The archive job waits for signing secrets and does not run on push.

This tree is a native Xcode project. It is not a website.
