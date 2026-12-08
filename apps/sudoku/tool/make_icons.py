#!/usr/bin/env python3
"""Draws the Sudoku app icon, and writes every size of it (and of the
launch screen's logo) that iOS, Android and the web need.

The icon is the game's own logo (see `SudokuMark` in
lib/widgets/sudoku_mark.dart): a three by three board of tiles with a
number in each corner and a raindrop on the lit tile in the middle, in the
colors of the default "Rainy" theme, with rain falling behind it.

The launch screen does not show the icon. It shows the studio's logo (CnG
Productions) on black, taken from packages/game_core/assets/branding/ and
only resized here. The app's own opening screen (`StudioIntro`) shows the
same logo at the same width, so the one runs into the other.

Run from apps/sudoku (needs Python 3 with Pillow: `pip install pillow`):

    python3 tool/make_icons.py [font.ttf]

The font is for the four numbers. Without one, Roboto Medium is taken from
the Flutter SDK that `flutter` on the PATH belongs to (Roboto is what the
game itself is set in on Android and the web).

It writes:

  ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png   (no transparency:
                                                          Apple refuses it)
  ios/Runner/Assets.xcassets/LaunchImage.imageset/*.png  (the studio logo,
                                                          for the launch screen)
  android/app/src/main/res/mipmap-*/ic_launcher.png
  android/app/src/main/res/drawable-*/launch_logo.png    (the studio logo)
  android/app/src/main/res/drawable-*/launch_splash_icon.png
                                                         (the same, with the
                                                          room Android 12 and
                                                          later want round it)
  web/favicon.png, web/icons/*.png                       (the browser tab and
                                                          "add to home screen")
  store/icon-1024.png                                    (for App Store Connect,
                                                          if it asks for one)
"""
import json
import math
import os
import random
import shutil
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

BACKGROUND_TOP = (0x3D, 0x4E, 0x5F)
BACKGROUND_BOTTOM = (0x1C, 0x25, 0x2F)
TILE = (0x17, 0x1F, 0x28)
LIT = (0x8C, 0xCB, 0xF2)
DIGIT = (0xF1, 0xF5, 0xF8)
RAIN = (0xDC, 0xEB, 0xF7)
# The numbers in the corner tiles, by (row, column).
DIGITS = {(0, 0): "5", (0, 2): "3", (2, 0): "7", (2, 2): "9"}

# Drawn this many times too big and then shrunk, for smooth edges.
OVERSAMPLE = 3

STUDIO_LOGO = "../../packages/game_core/assets/branding/cng_productions_logo_white.png"
# How wide the studio logo is on the launch screen, in points (iOS) or dp
# (Android). `StudioIntro.logoWidth` in game_core is the same number.
LAUNCH_LOGO_WIDTH = 240
# Android 12 and later show the launch picture inside a circle, 192 dp
# across, in the middle of a 288 dp square. The logo has to fit the circle.
SPLASH_CANVAS = 288
SPLASH_LOGO_WIDTH = 146


def digit_font():
    if len(sys.argv) > 1:
        return sys.argv[1]
    flutter = shutil.which("flutter")
    if flutter:
        font = os.path.join(
            os.path.dirname(os.path.realpath(flutter)),
            "cache/artifacts/material_fonts/Roboto-Medium.ttf",
        )
        if os.path.exists(font):
            return font
    raise SystemExit("Give a font for the numbers: python3 tool/make_icons.py font.ttf")


def drop(cx, cy, height, steps=60):
    """The outline of a raindrop `height` tall with its middle at (cx, cy):
    a circle with a point above it. (`SudokuMark` draws the same shape.)"""
    radius = height * 0.34
    centre = cy + height / 2 - radius
    tip = cy - height / 2
    reach = math.acos(radius / (centre - tip))
    start = -math.pi / 2 + reach
    end = -math.pi / 2 - reach + 2 * math.pi
    points = [(cx, tip)]
    for i in range(steps + 1):
        angle = start + (end - start) * i / steps
        points.append((cx + radius * math.cos(angle), centre + radius * math.sin(angle)))
    return points


def backdrop(size):
    """A rainy sky: blue-grey, lighter at the top, with rain falling a
    little aslant. The same rain every time."""
    column = Image.new("RGB", (1, size))
    for y in range(size):
        t = y / max(1, size - 1)
        column.putpixel(
            (0, y),
            tuple(
                round(a + (b - a) * t)
                for a, b in zip(BACKGROUND_TOP, BACKGROUND_BOTTOM)
            ),
        )
    image = column.resize((size, size)).convert("RGBA")
    rain = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(rain)
    chance = random.Random(5)
    lean = 0.16
    for _ in range(54):
        x = chance.uniform(-0.1, 1.1) * size
        y = chance.uniform(-0.08, 1.0) * size
        length = chance.uniform(0.07, 0.16) * size
        width = chance.uniform(0.006, 0.011) * size
        color = RAIN + (round(255 * chance.uniform(0.14, 0.30)),)
        end = (x - length * lean, y + length)
        draw.line([(x, y), end], fill=color, width=round(width))
        for px, py in ((x, y), end):
            draw.ellipse((px - width / 2, py - width / 2, px + width / 2, py + width / 2), fill=color)
    return Image.alpha_composite(image, rain)


def mark(size, background, font):
    """The 3x3 board, `size` pixels square, on `background` (an RGBA image
    of that size times OVERSAMPLE)."""
    big = size * OVERSAMPLE
    image = background
    board = big * 0.68
    # Three tiles and two gaps; a gap is a fifth of a tile.
    tile = board / (3 + 2 * 0.2)
    gap = tile * 0.2
    origin = (big - board) / 2
    radius = tile * 0.2
    places = [
        (row, column, origin + column * (tile + gap), origin + row * (tile + gap))
        for row in range(3)
        for column in range(3)
    ]
    # A soft shadow lifts the tiles off the rain.
    shadow = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    shade = ImageDraw.Draw(shadow)
    for _, _, left, top in places:
        shade.rounded_rectangle(
            (left, top + tile * 0.05, left + tile, top + tile * 1.05), radius=radius, fill=(0, 0, 0, 90)
        )
    image = Image.alpha_composite(image, shadow.filter(ImageFilter.GaussianBlur(tile * 0.07)))
    draw = ImageDraw.Draw(image)
    numbers = ImageFont.truetype(font, round(tile * 0.66))
    for row, column, left, top in places:
        lit = (row, column) == (1, 1)
        draw.rounded_rectangle((left, top, left + tile, top + tile), radius=radius, fill=LIT if lit else TILE)
        middle = (left + tile / 2, top + tile / 2)
        if lit:
            draw.polygon(drop(*middle, tile * 0.62), fill=TILE)
        elif (row, column) in DIGITS:
            draw.text(middle, DIGITS[(row, column)], font=numbers, fill=DIGIT, anchor="mm")
    return image.resize((size, size), Image.LANCZOS)


_master = None


def icon(size):
    """The app icon, with no transparency and square corners (the phone
    rounds them itself)."""
    global _master
    if _master is None:
        _master = mark(1024, backdrop(1024 * OVERSAMPLE), digit_font()).convert("RGB")
    return _master if size == 1024 else _master.resize((size, size), Image.LANCZOS)


def main():
    if not os.path.exists("lib/store_config.dart"):
        raise SystemExit("Run this from apps/sudoku.")

    icons = "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    with open(f"{icons}/Contents.json") as file:
        entries = json.load(file)["images"]
    for entry in entries:
        points = float(entry["size"].split("x")[0])
        scale = int(entry["scale"].rstrip("x"))
        pixels = round(points * scale)
        icon(pixels).save(f"{icons}/{entry['filename']}")
    print(f"{len({e['filename'] for e in entries})} iOS icons")

    logo = Image.open(STUDIO_LOGO).convert("RGBA")

    def studio_logo(width):
        return logo.resize((width, round(width * logo.height / logo.width)), Image.LANCZOS)

    launch = "ios/Runner/Assets.xcassets/LaunchImage.imageset"
    for scale, name in ((1, "LaunchImage.png"), (2, "LaunchImage@2x.png"), (3, "LaunchImage@3x.png")):
        studio_logo(LAUNCH_LOGO_WIDTH * scale).save(f"{launch}/{name}", optimize=True)
    print("3 iOS launch images")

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

    # The web: the browser rounds or masks these itself. The picture keeps
    # well inside the middle four fifths, which is all a "maskable" icon may
    # count on.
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
