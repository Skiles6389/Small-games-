#!/usr/bin/env python3
"""Draw Block Drop's Neon Arcade app icon for every iOS / Android / web size.

Glossy neon jelly T-cluster + single brick on near-black purple (#0B0614).
Full-bleed, no transparency, readable small.

Run from apps/blocks (needs Pillow):

    python3 tool/make_app_icons.py
"""
from __future__ import annotations

import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# Neon Arcade backdrop (lib/theme/neon_arcade.dart).
NAVY = (0x0B, 0x06, 0x14)
HOT_PINK = (0xFF, 0x2E, 0x9A)
ELECTRIC_BLUE = (0x2E, 0x8B, 0xFF)
LIME = (0x7C, 0xFF, 0x2E)
ORANGE = (0xFF, 0x8A, 0x1F)
CYAN = (0x2E, 0xFF, 0xF0)
VIOLET = (0xB4, 0x4D, 0xFF)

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


def _lerp(a: tuple[int, int, int], b: tuple[int, int, int], t: float):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def _rounded_mask(width: int, height: int, radius: float) -> Image.Image:
    mask = Image.new("L", (width, height), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, width - 1, height - 1), radius=radius, fill=255
    )
    return mask


def draw_jelly_cell(
    canvas: Image.Image,
    x: float,
    y: float,
    cell: float,
    color: tuple[int, int, int],
    *,
    squish: float = 1.0,
) -> None:
    w = cell
    h = cell * squish
    left = int(round(x))
    top = int(round(y + (cell - h) * 0.55))
    width = max(2, int(round(w)))
    height = max(2, int(round(h)))
    radius = min(width, height) * 0.32

    # Colored neon halo.
    halo = Image.new("RGBA", (width + 24, height + 24), (0, 0, 0, 0))
    ImageDraw.Draw(halo).ellipse(
        (2, 2, width + 20, height + 20),
        fill=(*color, 90),
    )
    halo = halo.filter(ImageFilter.GaussianBlur(radius=max(2.0, cell * 0.12)))
    canvas.alpha_composite(halo, (left - 12, top - 10))

    shadow = Image.new("RGBA", (width + 10, height + 12), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).ellipse(
        (1, int(height * 0.5), width + 7, height + 10),
        fill=(0, 0, 0, 80),
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(radius=max(1.2, cell * 0.07)))
    canvas.alpha_composite(shadow, (left - 3, top + int(height * 0.1)))

    body = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    top_c = _lerp((255, 255, 255), color, 0.28)
    mid_c = color
    bot_c = _lerp(color, (0x12, 0x06, 0x20), 0.32)
    for row in range(height):
        t = row / max(1, height - 1)
        if t < 0.45:
            c = _lerp(top_c, mid_c, t / 0.45)
        else:
            c = _lerp(mid_c, bot_c, (t - 0.45) / 0.55)
        bd.line([(0, row), (width, row)], fill=(*c, 245))
    mask = _rounded_mask(width, height, radius)
    body.putalpha(mask)

    glow = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse(
        (
            int(width * 0.12),
            int(height * 0.1),
            int(width * 0.88),
            int(height * 0.58),
        ),
        fill=(255, 255, 255, 110),
    )
    glow = glow.filter(ImageFilter.GaussianBlur(radius=max(1.5, cell * 0.09)))
    glow.putalpha(ImageChops.multiply(glow.getchannel("A"), mask))
    body = Image.alpha_composite(body, glow)

    rim = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    stroke = max(1, int(min(width, height) * 0.07))
    rim_c = _lerp(color, (0x20, 0x08, 0x28), 0.35)
    ImageDraw.Draw(rim).rounded_rectangle(
        (
            stroke // 2,
            stroke // 2,
            width - 1 - stroke // 2,
            height - 1 - stroke // 2,
        ),
        radius=max(1, radius - stroke * 0.3),
        outline=(*rim_c, 170),
        width=stroke,
    )
    body = Image.alpha_composite(body, rim)

    hl = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    hx0, hy0 = int(width * 0.14), int(height * 0.1)
    hx1, hy1 = int(width * 0.72), int(height * 0.36)
    hd = ImageDraw.Draw(hl)
    for row in range(hy0, max(hy0 + 1, hy1)):
        t = (row - hy0) / max(1, hy1 - hy0)
        hd.line([(hx0, row), (hx1, row)], fill=(255, 255, 255, int(210 * (1 - t))))
    clip = Image.new("L", (width, height), 0)
    ImageDraw.Draw(clip).rounded_rectangle(
        (hx0, hy0, hx1, hy1), radius=max(1, radius * 0.7), fill=255
    )
    hl.putalpha(ImageChops.multiply(ImageChops.multiply(hl.getchannel("A"), clip), mask))
    body = Image.alpha_composite(body, hl)

    canvas.alpha_composite(body, (left, top))


def draw_icon(size: int, *, safe_inset: float = 0.0) -> Image.Image:
    over = 3 if size >= 64 else 4
    s = size * over
    canvas = Image.new("RGBA", (s, s), (*NAVY, 255))

    # Soft magenta vignette / sun hint.
    sun = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    ImageDraw.Draw(sun).ellipse(
        (int(s * 0.18), int(s * 0.05), int(s * 0.82), int(s * 0.55)),
        fill=(*HOT_PINK, 40),
    )
    sun = sun.filter(ImageFilter.GaussianBlur(radius=max(4, s * 0.06)))
    canvas.alpha_composite(sun)

    pad = s * (0.14 + safe_inset * 0.12)
    usable = s - 2 * pad
    cols = 3
    gap = usable * 0.055
    cell = (usable - gap * (cols - 1)) / cols
    origin_x = pad
    origin_y = pad + usable * 0.02

    def cell_xy(c: int, r: int) -> tuple[float, float]:
        return origin_x + c * (cell + gap), origin_y + r * (cell + gap)

    squish = 0.92
    draw_jelly_cell(canvas, *cell_xy(0, 0), cell, HOT_PINK, squish=squish)
    draw_jelly_cell(canvas, *cell_xy(1, 0), cell, ORANGE, squish=squish)
    draw_jelly_cell(canvas, *cell_xy(2, 0), cell, VIOLET, squish=squish)
    draw_jelly_cell(canvas, *cell_xy(1, 1), cell, LIME, squish=squish)

    sx, sy = cell_xy(2, 2)
    draw_jelly_cell(
        canvas, sx - cell * 0.08, sy - cell * 0.12, cell, CYAN, squish=0.88
    )

    rgb = Image.new("RGB", (s, s), NAVY)
    rgb.paste(canvas, mask=canvas.split()[-1])
    return rgb.resize((size, size), Image.LANCZOS)


def save(path: str, image: Image.Image) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    image.save(path, optimize=True)
    print("wrote", os.path.relpath(path, ROOT), image.size, image.mode)


def main():
    master = draw_icon(1024)
    store = os.path.join(ROOT, "store")
    os.makedirs(store, exist_ok=True)
    save(os.path.join(store, "icon-1024.png"), master)

    ios = os.path.join(ROOT, "ios/Runner/Assets.xcassets/AppIcon.appiconset")
    for name, size in IOS_SIZES:
        img = master if size == 1024 else draw_icon(size)
        save(os.path.join(ios, name), img)

    for folder, size in ANDROID_MIPMAPS:
        save(
            os.path.join(ROOT, f"android/app/src/main/res/{folder}/ic_launcher.png"),
            draw_icon(size),
        )

    for rel, size in WEB_ICONS:
        save(os.path.join(ROOT, rel), draw_icon(size))

    for rel, size in WEB_MASKABLE:
        save(os.path.join(ROOT, rel), draw_icon(size, safe_inset=0.55))

    print("Block Drop neon arcade icons regenerated.")


if __name__ == "__main__":
    main()
