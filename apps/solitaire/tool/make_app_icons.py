#!/usr/bin/env python3
"""Draw Solitaire's Vintage Casino app icon for every iOS / Android / web size.

Cream ace of spades on deep green felt with a gold rim. Full-bleed, no
transparency, readable small.

Run from apps/solitaire (needs Pillow):

    python3 tool/make_app_icons.py
"""
from __future__ import annotations

import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

FELT = (0x0A, 0x2A, 0x20)
FELT_HI = (0x16, 0x5A, 0x42)
IVORY = (0xF7, 0xF1, 0xE3)
GOLD = (0xD4, 0xAF, 0x37)
BURGUNDY = (0x6B, 0x1E, 0x2A)
BLACK = (0x1A, 0x1A, 0x1A)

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
    img = Image.new("RGB", (size, size), FELT)
    draw = ImageDraw.Draw(img)

    # Soft radial felt.
    for r in range(size // 2, 0, -2):
        t = 1 - (r / (size / 2))
        color = _lerp(FELT_HI, FELT, min(1.0, t * 1.1))
        draw.ellipse(
            (size / 2 - r, size / 2 - r, size / 2 + r, size / 2 + r),
            fill=color,
        )

    pad = size * (0.18 if maskable else 0.14)
    card_w = size - 2 * pad
    card_h = card_w * 1.4
    if card_h > size - 2 * pad:
        card_h = size - 2 * pad
        card_w = card_h / 1.4
    left = (size - card_w) / 2
    top = (size - card_h) / 2
    radius = card_w * 0.1

    # Gold rim + ivory card.
    draw.rounded_rectangle(
        (left - size * 0.012, top - size * 0.012, left + card_w + size * 0.012, top + card_h + size * 0.012),
        radius=radius + size * 0.01,
        fill=GOLD,
    )
    draw.rounded_rectangle(
        (left, top, left + card_w, top + card_h),
        radius=radius,
        fill=IVORY,
    )

    # Ace + spade.
    try:
        font_big = ImageFont.truetype(
            os.path.join(ROOT, "assets/fonts/Cinzel-Variable.ttf"),
            int(card_w * 0.42),
        )
    except OSError:
        font_big = ImageFont.load_default()

    cx = left + card_w / 2
    cy = top + card_h * 0.42
    draw.text((cx, cy - card_h * 0.12), "A", fill=BLACK, font=font_big, anchor="mm")
    # Spade drawn geometrically so small sizes stay crisp.
    spade_s = card_w * 0.28
    sx, sy = cx, cy + card_h * 0.18
    draw.ellipse((sx - spade_s * 0.55, sy - spade_s * 0.55, sx, sy + spade_s * 0.15), fill=BLACK)
    draw.ellipse((sx, sy - spade_s * 0.55, sx + spade_s * 0.55, sy + spade_s * 0.15), fill=BLACK)
    draw.polygon(
        [
            (sx, sy - spade_s * 0.95),
            (sx + spade_s * 0.62, sy + spade_s * 0.05),
            (sx - spade_s * 0.62, sy + spade_s * 0.05),
        ],
        fill=BLACK,
    )
    draw.polygon(
        [
            (sx, sy + spade_s * 0.05),
            (sx - spade_s * 0.18, sy + spade_s * 0.55),
            (sx + spade_s * 0.18, sy + spade_s * 0.55),
        ],
        fill=BLACK,
    )

    # Tiny burgundy pip in a corner for casino color.
    pip = size * 0.06
    draw.ellipse((left + card_w * 0.12, top + card_h * 0.1, left + card_w * 0.12 + pip, top + card_h * 0.1 + pip), fill=BURGUNDY)

    return img


def save(path: str, img: Image.Image) -> None:
    full = os.path.join(ROOT, path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    img.save(full, "PNG")
    print("wrote", path)


def main() -> None:
    master = draw_icon(1024)
    save("store/icon-1024.png", master)

    ios_dir = "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    for name, size in IOS_SIZES:
        save(f"{ios_dir}/{name}", draw_icon(size))

    for folder, size in ANDROID_MIPMAPS:
        save(f"android/app/src/main/res/{folder}/ic_launcher.png", draw_icon(size))

    for path, size in WEB_ICONS:
        save(path, draw_icon(size))
    for path, size in WEB_MASKABLE:
        save(path, draw_icon(size, maskable=True))


if __name__ == "__main__":
    main()
