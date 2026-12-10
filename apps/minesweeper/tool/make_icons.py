#!/usr/bin/env python3
"""Draws the Minefield app icon and writes every size of it (and of the
studio launch-screen logo) that iOS, Android and the web need.

The icon is tropical water, the ship, and a mine — bold enough to read at
small sizes. The launch screen still shows the studio's CnG Productions
logo on black (same asset and sizes as Sudoku / StudioIntro).

Run from apps/minesweeper (needs Pillow):

    python3 tool/make_icons.py
"""
from __future__ import annotations

import json
import math
import os

from PIL import Image, ImageDraw

OVERSAMPLE = 3
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STUDIO_LOGO = os.path.normpath(
    os.path.join(
        ROOT,
        "../../packages/game_core/assets/branding/cng_productions_logo_white.png",
    )
)
LAUNCH_LOGO_WIDTH = 240
SPLASH_CANVAS = 288
SPLASH_LOGO_WIDTH = 146


def lerp(a, b, t):
    return tuple(int(round(x + (y - x) * t)) for x, y in zip(a, b))


def backdrop(size: int) -> Image.Image:
    """Sunny Caribbean sky over turquoise water."""
    sky_top = (0x4E, 0xC8, 0xF0)
    horizon = (0xFF, 0xC9, 0x78)
    water_top = (0x2E, 0xD4, 0xC8)
    water_bottom = (0x0B, 0x7A, 0x86)
    sea = int(size * 0.46)
    image = Image.new("RGB", (size, size))
    px = image.load()
    for y in range(size):
        if y < sea:
            t = y / max(1, sea - 1)
            color = lerp(sky_top, horizon, t)
        else:
            t = (y - sea) / max(1, size - sea - 1)
            color = lerp(water_top, water_bottom, t)
        for x in range(size):
            px[x, y] = color
    draw = ImageDraw.Draw(image)
    sun = (int(size * 0.78), int(size * 0.18))
    r = int(size * 0.12)
    draw.ellipse((sun[0] - r * 1.6, sun[1] - r * 1.6, sun[0] + r * 1.6, sun[1] + r * 1.6), fill=(255, 231, 160))
    draw.ellipse((sun[0] - r, sun[1] - r, sun[0] + r, sun[1] + r), fill=(255, 244, 200))
    draw.ellipse((sun[0] - int(r * 0.7), sun[1] - int(r * 0.7), sun[0] + int(r * 0.7), sun[1] + int(r * 0.7)), fill=(255, 211, 106))
    return image.convert("RGBA")


def ship(draw: ImageDraw.ImageDraw, size: int) -> None:
    """A simple destroyer, bow to the right, sitting on the waterline."""
    sea = size * 0.52
    l = size * 0.78
    cx = size * 0.48
    u = size * 0.01
    hull = (0xCA, 0xD1, 0xD9, 255)
    hull_dark = (0x6F, 0x79, 0x85, 255)
    house = (0xD0, 0xD6, 0xDC, 255)
    antifoul = (0x7A, 0x32, 0x30, 255)
    foam = (0xEA, 0xF5, 0xF7, 255)

    def x(along):
        return cx + l * along

    def y(up):
        return sea - u * up

    hull_pts = [
        (x(-0.48), y(7)),
        (x(0.46), y(11)),
        (x(0.50), y(0)),
        (x(0.46), y(-3.5)),
        (x(-0.46), y(-3.5)),
        (x(-0.49), y(0)),
    ]
    draw.polygon(hull_pts, fill=hull)
    draw.rectangle((x(-0.48), y(1.2), x(0.48), sea), fill=(0x12, 0x17, 0x1E, 255))
    draw.rectangle((x(-0.46), sea, x(0.46), y(-3.5)), fill=antifoul)
    draw.polygon(
        [(x(-0.12), y(7)), (x(0.16), y(18)), (x(-0.08), y(18)), (x(-0.28), y(7))],
        fill=house,
    )
    draw.polygon(
        [(x(0.02), y(18)), (x(0.12), y(24)), (x(0.0), y(24)), (x(-0.06), y(18))],
        fill=hull_dark,
    )
    mast_x = x(0.04)
    draw.line([(mast_x, y(24)), (mast_x, y(34))], fill=hull, width=max(2, int(size * 0.012)))
    draw.polygon(
        [(x(-0.48), y(13)), (x(-0.58), y(11)), (x(-0.48), y(9))],
        fill=(0xE8, 0xC3, 0x6A, 255),
    )
    draw.polygon(
        [
            (x(0.42), sea + u),
            (x(0.52), y(4)),
            (x(0.36), sea + u * 0.4),
            (x(0.20), sea + u),
        ],
        fill=foam,
    )


def mine(draw: ImageDraw.ImageDraw, size: int, at, radius: float) -> None:
    cx, cy = at
    spikes = 8
    horn = (0xA9, 0xB3, 0xC4, 255)
    for i in range(spikes):
        angle = math.pi * 2 * i / spikes - math.pi / 8
        x2 = cx + math.cos(angle) * radius * 1.35
        y2 = cy + math.sin(angle) * radius * 1.35
        draw.line([(cx, cy), (x2, y2)], fill=horn, width=max(3, int(radius * 0.22)))
        hr = radius * 0.16
        draw.ellipse((x2 - hr, y2 - hr, x2 + hr, y2 + hr), fill=horn)
    body = (cx - radius, cy - radius, cx + radius, cy + radius)
    draw.ellipse(body, fill=(0x3A, 0x44, 0x58, 255))
    highlight = (
        cx - radius * 0.55,
        cy - radius * 0.65,
        cx + radius * 0.15,
        cy + radius * 0.05,
    )
    draw.ellipse(highlight, fill=(0x9A, 0xA5, 0xB8, 255))


def mark(size: int) -> Image.Image:
    big = size * OVERSAMPLE
    image = backdrop(big)
    draw = ImageDraw.Draw(image)
    ship(draw, big)
    mine(draw, big, (big * 0.22, big * 0.78), big * 0.11)
    mine(draw, big, (big * 0.82, big * 0.72), big * 0.08)
    return image.resize((size, size), Image.LANCZOS).convert("RGB")


_master = None


def icon(size: int) -> Image.Image:
    global _master
    if _master is None:
        _master = mark(1024)
    return _master if size == 1024 else _master.resize((size, size), Image.LANCZOS)


def studio_sizes():
    logo = Image.open(STUDIO_LOGO).convert("RGBA")

    def studio_logo(width: int) -> Image.Image:
        return logo.resize((width, round(width * logo.height / logo.width)), Image.LANCZOS)

    return studio_logo


def main():
    os.chdir(ROOT)
    icons = "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    with open(f"{icons}/Contents.json") as file:
        entries = json.load(file)["images"]
    for entry in entries:
        points = float(entry["size"].split("x")[0])
        scale = int(entry["scale"].rstrip("x"))
        pixels = round(points * scale)
        icon(pixels).save(f"{icons}/{entry['filename']}")
    print(f"{len({e['filename'] for e in entries})} iOS icons")

    studio_logo = studio_sizes()
    launch = "ios/Runner/Assets.xcassets/LaunchImage.imageset"
    for scale, name in ((1, "LaunchImage.png"), (2, "LaunchImage@2x.png"), (3, "LaunchImage@3x.png")):
        studio_logo(LAUNCH_LOGO_WIDTH * scale).save(f"{launch}/{name}", optimize=True)
    print("3 iOS launch images (studio logo)")

    densities = (("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4))
    for folder, scale in densities:
        icon(round(48 * scale)).save(f"android/app/src/main/res/mipmap-{folder}/ic_launcher.png")
        drawable = f"android/app/src/main/res/drawable-{folder}"
        os.makedirs(drawable, exist_ok=True)
        studio_logo(round(LAUNCH_LOGO_WIDTH * scale)).save(f"{drawable}/launch_logo.png", optimize=True)
        canvas = Image.new("RGBA", (round(SPLASH_CANVAS * scale),) * 2, (0, 0, 0, 0))
        small = studio_logo(round(SPLASH_LOGO_WIDTH * scale))
        canvas.paste(small, ((canvas.width - small.width) // 2, (canvas.height - small.height) // 2), small)
        canvas.save(f"{drawable}/launch_splash_icon.png", optimize=True)
    print("5 Android icons, 5 launch logos, 5 Android 12 splash icons")

    web = {
        "web/favicon.png": 64,
        "web/icons/Icon-192.png": 192,
        "web/icons/Icon-512.png": 512,
        "web/icons/Icon-maskable-192.png": 192,
        "web/icons/Icon-maskable-512.png": 512,
        "web/icons/apple-touch-icon.png": 180,
    }
    for name, pixels in web.items():
        icon(pixels).save(name, optimize=True)
    print(f"{len(web)} web icons")

    os.makedirs("store", exist_ok=True)
    icon(1024).save("store/icon-1024.png")
    print("store/icon-1024.png")


if __name__ == "__main__":
    main()
