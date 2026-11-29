#!/usr/bin/env python3
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent
FONT = "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"
FONTB = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"
LABELS = {
    "01_title": "01 标题 / Title",
    "02_gameplay_boss": "02 首领攻门 / Boss attack",
    "03_buildings": "03 建筑升级 / Buildings",
    "04_bosses": "04 首领选择 / Bosses",
    "05_shop": "05 商店 / Shop",
    "06_wardrobe": "06 衣橱 / Wardrobe",
}
ROWS = [
    ("iPhone 6.9\"  1320×2868", ROOT / "iphone_69"),
    ("iPhone 6.5\"  1284×2778", ROOT / "iphone_65"),
]
THUMB_W = 240
PAD, GAP, HEAD, FOOT = 28, 16, 72, 28

def font(path, size):
    try:
        return ImageFont.truetype(path, size=size, index=0)
    except Exception:
        return ImageFont.load_default()

def main():
    title_f = font(FONTB, 28)
    sub_f = font(FONT, 16)
    lab_f = font(FONT, 14)
    thumbs = []
    for title, folder in ROWS:
        files = sorted(folder.glob("0*.png"))
        row = []
        for f in files:
            im = Image.open(f).convert("RGB")
            h = int(im.height * THUMB_W / im.width)
            row.append((f.stem, im.resize((THUMB_W, h), Image.Resampling.LANCZOS)))
        thumbs.append((title, row))
    if not any(r for _, r in thumbs):
        raise SystemExit("no shots")
    n = max(len(r) for _, r in thumbs)
    sample_h = next(im.height for _, r in thumbs for _, im in r)
    width = PAD * 2 + n * THUMB_W + (n - 1) * GAP
    height = HEAD + FOOT + len(ROWS) * (sample_h + 36 + GAP + 24)
    canvas = Image.new("RGB", (width, height), "#14131c")
    dr = ImageDraw.Draw(canvas)
    dr.text((PAD, 16), "宵禁楼  App Store 截图  ·  build 12", font=title_f, fill="#e8d9a0")
    y = HEAD
    for title, row in thumbs:
        dr.text((PAD, y), title, font=sub_f, fill="#cbb6ff")
        y += 26
        x = PAD
        for stem, im in row:
            canvas.paste(im, (x, y))
            dr.rectangle([x, y, x + im.width - 1, y + im.height - 1], outline="#3a3550")
            dr.text((x, y + im.height + 6), LABELS.get(stem, stem), font=lab_f, fill="#d8d0e8")
            x += THUMB_W + GAP
        y += sample_h + 36 + GAP
    out = ROOT / "contact_sheet.png"
    canvas.save(out, "PNG")
    print("wrote", out, canvas.size)

if __name__ == "__main__":
    main()
