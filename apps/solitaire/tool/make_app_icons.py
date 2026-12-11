#!/usr/bin/env python3
"""Draw Solitaire's Vintage Casino app icon for every iOS / Android / web size.

Cream ace of spades on deep green felt with a gold rim. Full-bleed, no
transparency, readable small. The spade is the real DejaVu Sans Bold ♠
glyph (classic pointed lobes + flared stem), not a geometric approximation.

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

# Prefer bold DejaVu — its U+2660 is a correct classic spade.
_SPADE_FONT_CANDIDATES = [
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
]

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


def _load_spade_font(px: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for path in _SPADE_FONT_CANDIDATES:
        if os.path.isfile(path):
            return ImageFont.truetype(path, px)
    return ImageFont.load_default()


def _cubic(p0, p1, p2, p3, steps=32):
    pts = []
    for i in range(steps + 1):
        t = i / steps
        u = 1.0 - t
        x = (
            u * u * u * p0[0]
            + 3 * u * u * t * p1[0]
            + 3 * u * t * t * p2[0]
            + t * t * t * p3[0]
        )
        y = (
            u * u * u * p0[1]
            + 3 * u * u * t * p1[1]
            + 3 * u * t * t * p2[1]
            + t * t * t * p3[1]
        )
        pts.append((x, y))
    return pts


def _quad(p0, p1, p2, steps=24):
    pts = []
    for i in range(steps + 1):
        t = i / steps
        u = 1.0 - t
        x = u * u * p0[0] + 2 * u * t * p1[0] + t * t * p2[0]
        y = u * u * p0[1] + 2 * u * t * p1[1] + t * t * p2[1]
        pts.append((x, y))
    return pts


# DejaVu Sans Bold ♠ outline in a 0–100 box (same as SuitPaths._spade).
_SPADE_OPS = [
    ("M", (50.19, 4.0)),
    ("Q", (57.47, 14.3), (74.18, 31.32)),
    ("Q", (92.52, 48.46), (92.98, 51.97)),
    ("Q", (96.0, 57.21), (96.0, 62.15)),
    ("L", (96.0, 64.61)),
    ("Q", (96.0, 74.91), (83.47, 80.83)),
    ("Q", (79.36, 82.19), (74.41, 82.19)),
    ("Q", (62.5, 82.19), (55.15, 68.56)),
    ("L", (51.9, 68.56)),
    ("L", (51.9, 69.3)),
    ("Q", (51.9, 86.75), (58.32, 96.0)),
    ("L", (41.68, 96.0)),
    ("L", (41.68, 95.63)),
    ("Q", (48.26, 86.32), (48.26, 68.75)),
    ("L", (48.03, 68.56)),
    ("L", (45.09, 68.56)),
    ("L", (41.45, 73.99)),
    ("Q", (34.87, 82.19), (25.05, 82.19)),
    ("Q", (10.58, 82.19), (4.7, 69.3)),
    ("L", (4.0, 64.8)),
    ("L", (4.0, 61.96)),
    ("Q", (4.0, 50.68), (18.47, 38.16)),
    ("Q", (42.84, 14.36), (49.73, 4.18)),
    ("L", (49.96, 4.0)),
    ("Z",),
]


def _sample_ops(ops, origin, scale, steps=20):
    """Rasterize SVG-like ops into a polygon point list."""
    pts: list[tuple[float, float]] = []
    cur = (0.0, 0.0)

    def map_pt(p):
        return (origin[0] + p[0] * scale, origin[1] + p[1] * scale)

    for op in ops:
        kind = op[0]
        if kind == "M":
            cur = map_pt(op[1])
            pts.append(cur)
        elif kind == "L":
            cur = map_pt(op[1])
            pts.append(cur)
        elif kind == "Q":
            end = map_pt(op[2])
            ctrl = map_pt(op[1])
            pts.extend(_quad(cur, ctrl, end, steps=steps)[1:])
            cur = end
        elif kind == "C":
            end = map_pt(op[3])
            pts.extend(_cubic(cur, map_pt(op[1]), map_pt(op[2]), end, steps=steps)[1:])
            cur = end
        elif kind == "Z":
            break
    return pts


def draw_spade(draw: ImageDraw.ImageDraw, cx: float, cy: float, size: float) -> None:
    """Draw a classic ♠ (DejaVu outline) centered at (cx, cy)."""
    origin = (cx - size / 2, cy - size / 2)
    scale = size / 100.0
    pts = _sample_ops(_SPADE_OPS, origin, scale)
    draw.polygon(pts, fill=BLACK)


def draw_spade_glyph(
    draw: ImageDraw.ImageDraw, cx: float, cy: float, size: float
) -> None:
    """Prefer the live DejaVu ♠ glyph; fall back to the extracted outline."""
    font = _load_spade_font(max(8, int(size * 0.95)))
    if isinstance(font, ImageFont.FreeTypeFont):
        draw.text((cx, cy), "♠", fill=BLACK, font=font, anchor="mm")
    else:
        draw_spade(draw, cx, cy, size)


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
        (
            left - size * 0.012,
            top - size * 0.012,
            left + card_w + size * 0.012,
            top + card_h + size * 0.012,
        ),
        radius=radius + size * 0.01,
        fill=GOLD,
    )
    draw.rounded_rectangle(
        (left, top, left + card_w, top + card_h),
        radius=radius,
        fill=IVORY,
    )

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

    # Real ♠ glyph (or extracted outline fallback).
    draw_spade_glyph(draw, cx, cy + card_h * 0.20, card_w * 0.52)

    # Tiny burgundy accent pip in a corner.
    pip = size * 0.06
    draw.ellipse(
        (
            left + card_w * 0.12,
            top + card_h * 0.1,
            left + card_w * 0.12 + pip,
            top + card_h * 0.1 + pip,
        ),
        fill=BURGUNDY,
    )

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
