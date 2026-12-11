#!/usr/bin/env python3
"""Draw 2048: Gem Merge jewelry-box app icon for iOS / Android / web.

Warm dark wood (#1A100C) with a faceted diamond gem and gold trim.

Run from apps/merge2048 (needs Pillow):

    python3 tool/make_app_icons.py
"""
from __future__ import annotations

import os

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

WOOD = (0x1A, 0x10, 0x0C)
WOOD_MID = (0x2A, 0x1C, 0x14)
GOLD = (0xD4, 0xAF, 0x37)
GOLD_SOFT = (0xE8, 0xD5, 0xA3)
DIAMOND_HI = (0xFF, 0xFF, 0xFF)
DIAMOND = (0xE8, 0xF4, 0xFF)
DIAMOND_SHADE = (0x88, 0xA8, 0xC8)
RUBY = (0xC0, 0x28, 0x48)
SAPPHIRE = (0x2A, 0x5A, 0xD0)
EMERALD = (0x1F, 0xA8, 0x6A)

IOS_SIZES = [
    ("Icon-App-20x20@1x.png", 20),
    ("Icon-App-20x20@2x.png", 40),
    ("Icon-App-20x20@3x.png", 60),
    ("Icon-App-29x29@1x.png", 29),
    ("Icon-App-29x29@2x.png", 58),
    ("Icon-App-29x29@3x.png", 87),
    ("Icon-App-40x40@1x.png", 40),
    ("Icon-App-40x40@2x.png", 80),
    ("Icon-App-40x40@3x.png", 120),
    ("Icon-App-60x60@2x.png", 120),
    ("Icon-App-60x60@3x.png", 180),
    ("Icon-App-76x76@1x.png", 76),
    ("Icon-App-76x76@2x.png", 152),
    ("Icon-App-83.5x83.5@2x.png", 167),
    ("Icon-App-1024x1024@1x.png", 1024),
]

ANDROID_MIPMAPS = [
    ("mipmap-mdpi", 48),
    ("mipmap-hdpi", 72),
    ("mipmap-xhdpi", 96),
    ("mipmap-xxhdpi", 144),
    ("mipmap-xxxhdpi", 192),
]

WEB_ICONS = [
    ("web/favicon.png", 32),
    ("web/icons/Icon-192.png", 192),
    ("web/icons/Icon-512.png", 512),
    ("web/icons/apple-touch-icon.png", 180),
]

WEB_MASKABLE = [
    ("web/icons/Icon-maskable-192.png", 192),
    ("web/icons/Icon-maskable-512.png", 512),
]


def _lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def draw_icon(size: int, *, maskable: bool = False) -> Image.Image:
    img = Image.new("RGB", (size, size), WOOD)
    draw = ImageDraw.Draw(img)

    # Soft radial wood wash.
    for y in range(size):
        for x in range(size):
            dx = (x + 0.5) / size - 0.5
            dy = (y + 0.5) / size - 0.55
            d = (dx * dx + dy * dy) ** 0.5
            t = max(0.0, min(1.0, d * 1.6))
            img.putpixel((x, y), _lerp(WOOD_MID, WOOD, t))

    margin = size * (0.18 if maskable else 0.12)
    box = [margin, margin, size - margin, size - margin]
    draw.rounded_rectangle(box, radius=size * 0.12, outline=GOLD, width=max(2, size // 48))

    cx, cy = size / 2, size / 2 + size * 0.02
    s = size * 0.28

    # Central diamond facets.
    diamond = [
        (cx, cy - s),
        (cx + s * 0.72, cy - s * 0.15),
        (cx + s * 0.45, cy + s * 0.85),
        (cx - s * 0.45, cy + s * 0.85),
        (cx - s * 0.72, cy - s * 0.15),
    ]
    draw.polygon(diamond, fill=DIAMOND)
    draw.polygon(
        [diamond[0], diamond[1], (cx, cy + s * 0.1)],
        fill=DIAMOND_HI,
    )
    draw.polygon(
        [diamond[0], diamond[4], (cx, cy + s * 0.1)],
        fill=_lerp(DIAMOND, DIAMOND_SHADE, 0.35),
    )
    draw.polygon(
        [diamond[1], diamond[2], (cx, cy + s * 0.1)],
        fill=DIAMOND_SHADE,
    )
    draw.polygon(
        [diamond[4], diamond[3], (cx, cy + s * 0.1)],
        fill=_lerp(DIAMOND_SHADE, DIAMOND, 0.3),
    )
    draw.line(diamond + [diamond[0]], fill=GOLD_SOFT, width=max(1, size // 128))

    # Small satellite gems.
    def small_gem(x, y, r, color_hi, color, color_lo):
        draw.ellipse([x - r, y - r, x + r, y + r], fill=color)
        draw.ellipse(
            [x - r * 0.55, y - r * 0.7, x + r * 0.15, y - r * 0.05],
            fill=color_hi,
        )
        draw.arc(
            [x - r, y - r, x + r, y + r],
            start=20,
            end=200,
            fill=color_lo,
            width=max(1, size // 160),
        )

    r = size * 0.07
    small_gem(cx - s * 0.95, cy - s * 0.55, r, (0xFF, 0xA0, 0xB8), RUBY, (0x68, 0x08, 0x18))
    small_gem(cx + s * 0.95, cy - s * 0.4, r * 0.9, (0x90, 0xC0, 0xFF), SAPPHIRE, (0x10, 0x28, 0x78))
    small_gem(cx - s * 0.15, cy + s * 1.05, r * 0.85, (0x80, 0xF0, 0xB8), EMERALD, (0x0A, 0x5A, 0x38))

    return img


def save(path: str, img: Image.Image) -> None:
    full = os.path.join(ROOT, path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    img.save(full, "PNG")
    print("wrote", path)


def main() -> None:
    master = draw_icon(1024)
    ios_dir = "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    for name, size in IOS_SIZES:
        save(f"{ios_dir}/{name}", master.resize((size, size), Image.Resampling.LANCZOS))

    for folder, size in ANDROID_MIPMAPS:
        save(
            f"android/app/src/main/res/{folder}/ic_launcher.png",
            master.resize((size, size), Image.Resampling.LANCZOS),
        )

    for path, size in WEB_ICONS:
        save(path, master.resize((size, size), Image.Resampling.LANCZOS))

    for path, size in WEB_MASKABLE:
        save(path, draw_icon(size, maskable=True))

    save("store/icon-1024.png", master)
    print("done")


if __name__ == "__main__":
    main()
