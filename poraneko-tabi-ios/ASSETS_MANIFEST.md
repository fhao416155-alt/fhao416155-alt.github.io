# ぽらねこ旅 asset manifest

Drop replacement art in beside the names below. The app already ships a working set, and `scripts/sync_art_drop.sh` copies a later artist drop into these paths.

## Identifiers

| Item | Value |
| --- | --- |
| Display name (ja) | ぽらねこ旅 |
| Display name (zh-Hans) | 喵拍旅账 |
| Bundle ID | `com.fhao.poranekotabi` |
| Widget bundle ID | `com.fhao.poranekotabi.widget` |
| App Group | `group.com.fhao.poranekotabi` |
| Team | `8J37HUKTD9` |

## Themes

`Shared/Resources/themes.json` is bundled in the app and the widget. The same JSON is embedded in `ThemeFile.embeddedJSON`, so every theme still works if the file is missing. When a newer file is dropped in, each matching `id` replaces the built-in record. Any of the six ids the file omits stay available from the built-in set.

```json
{
  "version": "1.1",
  "defaultThemeId": "warm_jp",
  "themes": [
    {
      "id": "sakura_sweet",
      "nameJa": "さくらスイーツ",
      "nameZh": "樱花甜粉",
      "group": "girl",
      "isDefault": false,
      "paperTexture": "paper_sakura_sweet",
      "colors": { }
    }
  ]
}
```

`group` is `"girl"` or `"boy"`. If an older file omits `group`, the decoder infers it: `sakura_sweet`, `dreamy_lavender`, and `strawberry_milk` are girl themes; every other id is a boy theme.

Version 3 is a full skin. Each theme adds `backgroundImage`, `mascotImage`, and `avatarImage` (asset names are the file name without its folder or extension). The app and the widget catalogs include:

- `bg_sakura_sweet`, `bg_dreamy_lavender`, `bg_strawberry_milk`, `bg_warm_jp`, `bg_matcha_forest`, `bg_midnight_sky`
- `bg_custom_photo_demo` (picker thumbnail only; the live background is still the photo the user picks)
- `cat_<id>` costumed mascots and `avatar_<id>` avatars

`isDark`, optional `pattern` (`polka_dots` or `starfield`, used when a background image is missing), and `customPhotoBackground` stay in the file. Color tokens accept `#RRGGBB` and `rgba(r,g,b,a)`. Group labels come from the file: ガーリー / ボーイ.

`paperTexture` is optional. When it is absent, the app looks for an imageset named `paper_<id>` (for example `paper_warm_jp`). A missing imageset is ignored. On a dark theme the paper texture is not multiplied over the night sky.

### Built-in lineup

The switcher shows two sections, then the photo mode.

女の子向け / 女生向 (`group: "girl"`):

1. `sakura_sweet` — さくらスイーツ / 樱花甜粉
2. `dreamy_lavender` — ゆめかわラベンダー / 梦幻淡紫少女风
3. `strawberry_milk` — いちごミルク / 草莓牛奶甜心风

男の子向け / 男生向 (`group: "boy"`):

4. `warm_jp` — ぽかぽか和風 / 和风深蓝金 (**default**)
5. `matcha_forest` — まっちゃの森 / 抹茶森系
6. `midnight_sky` — よぞらネイビー / 星空暗夜蓝 (dark night sky; light text)

`custom_photo` is not a theme row. It is the seventh mode, labeled from `customPhotoBackground` (じぶんの写真背景 / 自选照片背景). The photo comes from the library or an existing journal page, is stored in the App Group as `custom-background.jpg`, and is drawn with the file's blur and veil defaults. Cards use a frosted material while that mode is active. The widget reads the same App Group keys.

| UserDefaults key | Meaning |
| --- | --- |
| `theme.id` | Active theme id, or `custom_photo` |
| `theme.blurRadius` | Blur radius, default 16 |
| `theme.overlayOpacity` | White veil, default 0.42 |
| `theme.customBackgroundPath` | `custom-background.jpg` |

Color keys, all `#RRGGBB`:

`bgTop`, `bgBottom`, `cardBg`, `cardBgSecondary`, `cardBorder`, `cardInnerRing`, `heroBannerTop`, `heroBannerBottom`, `heroBannerBorder`, `heroBannerTitle`, `heroBannerSub`, `tabBarBg`, `tabBarBorder`, `tabBarActive`, `tabBarInactive`, `primaryButtonTop`, `primaryButtonBottom`, `primaryButtonShadow`, `textPrimary`, `textTitle`, `textSecondary`, `accentPink`, `accentGreen`, `accentGold`, `mapUnvisited`, `mapStroke`, `mapVisitedPrimary`, `mapVisitedSecondary`.

`warm_jp`, `sakura_sweet`, and `matcha_forest` keep the artist hex values. `dreamy_lavender`, `strawberry_milk`, and `midnight_sky` ship with built-in tokens until an updated `themes.json` replaces them.

A background whose `bgTop` is dark (よぞらネイビー) switches the status bar to light content. Light themes stay light. Do not force `UIUserInterfaceStyle` to Light.

## App imagesets

PNGs live in `PoranekoTabi/Assets.xcassets/<name>.imageset`. Names match the filename without `@3x` or the extension. SwiftUI scales them.

Mascot, zero offset, shared 1024 canvas: `cat_base`, `acc_kyoto_foxmask`, `acc_tokyo_tower`, `acc_osaka_takoyaki`, `acc_hokkaido_snow`, `acc_okinawa_hibiscus`, `acc_fuji_bandana`. Avatar: `cat_avatar`.

Stickers: `face_strawberry`, `face_paw`, `face_heart`, `face_sakura`, `face_ribbon`, `face_star`, `face_flower`, `face_cloud`, `face_cat`, `weather_sunny`, `weather_cloudy`, `weather_rainy`, `weather_snowy`, `weather_sakura`, `souvenir_kyoto_foxmask`, `souvenir_tokyo_tower`, `souvenir_osaka_takoyaki`, `souvenir_hokkaido_snow`, `souvenir_okinawa_hibiscus`, `souvenir_fuji_bandana`, `stamp_paw_pink`, `stamp_paw_gold`.

Frames (1170×1440), photo window from `PoranekoTabi/Resources/frames_spec.json` `photoRectNormalized`:

| id | asset | photo rect (x, y, w, h) |
| --- | --- | --- |
| `frame_polaroid_cream` | `frame_polaroid_cream` | 0.0718, 0.0667, 0.8564, 0.6958 |
| `frame_sakura_washi` | `frame_sakura_washi` | see `frames_spec.json` |
| `frame_ticket_kraft` | `frame_ticket_kraft` | see `frames_spec.json` |
| `frame_cat_ears` | `frame_cat_ears` | see `frames_spec.json` |

Long-image templates: `long_collage_warm_gold`, `long_collage_scrapbook` (1170×2532).

App icon: `AppIcon.appiconset` light and dark 1024. Launch color: `LaunchBackground` `#FFF3E2`.

Widget catalog (`PoranekoWidget/Assets.xcassets`): `cat_avatar`, `stamp_paw_pink`, `stamp_paw_gold`.

## Map

`PoranekoTabi/Resources/japan_47_prefectures.svg`

- viewBox `0 0 1000 1100`
- one `<path id="JP-01" … id="JP-47">` per prefecture, with `data-name-ja` and an absolute `M`/`L`/`Z` `d`
- Okinawa is the top-left inset, not the geographic south. The dashed inset is `x=46 y=72 width=240 height=205`

`mascot_layers.json` and `frames_spec.json` sit next to the SVG. Accessory PNGs share the cat canvas, so the view stacks them with no anchor offset.

Do not add the source tar, screen mockups, or preview renders to the app bundle.
