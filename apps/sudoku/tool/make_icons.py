#!/usr/bin/env python3
"""Draws the Sudoku app icon, and writes every size of it (and of the
launch screen's logo) that iOS and Android need.

The icon is the game's own logo (see `_Logo` in lib/screens/home_screen.dart):
a three by three board of tiles with the middle one lit, in the colors of
the default "Midnight" theme.

The launch screen does not show the icon. It shows the studio's logo (CnG
Productions) on black, taken from packages/game_core/assets/branding/ and
only resized here. The app's own opening screen (`StudioIntro`) shows the
same logo at the same width, so the one runs into the other.

Run from apps/sudoku (needs Python 3 with Pillow: `pip install pillow`):

    python3 tool/make_icons.py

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
  store/icon-1024.png                                    (for App Store Connect,
                                                          if it asks for one)
"""
import json
import os

from PIL import Image, ImageDraw

BACKGROUND_TOP = (0x11, 0x1C, 0x31)
BACKGROUND_BOTTOM = (0x0A, 0x12, 0x20)
TILE = (0x1C, 0x2B, 0x45)
LIT = (0x7F, 0xCF, 0xC4)

# Drawn this many times too big and then shrunk, for smooth edges.
OVERSAMPLE = 4

STUDIO_LOGO = "../../packages/game_core/assets/branding/cng_productions_logo_white.png"
# How wide the studio logo is on the launch screen, in points (iOS) or dp
# (Android). `StudioIntro.logoWidth` in game_core is the same number.
LAUNCH_LOGO_WIDTH = 240
# Android 12 and later show the launch picture inside a circle, 192 dp
# across, in the middle of a 288 dp square. The logo has to fit the circle.
SPLASH_CANVAS = 288
SPLASH_LOGO_WIDTH = 146


def mark(size, background):
    """The 3x3 board, `size` pixels square, on `background` (an RGB image of
    that size, or None for a transparent one). The board fills 66% of an icon
    and all of a bare mark."""
    big = size * OVERSAMPLE
    if background is None:
        image = Image.new("RGBA", (big, big), (0, 0, 0, 0))
        board = big
    else:
        image = background.resize((big, big)).convert("RGBA")
        board = big * 0.66
    draw = ImageDraw.Draw(image)
    # Three tiles and two gaps; a gap is 0.23 of a tile.
    tile = board / (3 + 2 * 0.23)
    gap = tile * 0.23
    origin = (big - board) / 2
    radius = tile * 0.22
    for row in range(3):
        for column in range(3):
            left = origin + column * (tile + gap)
            top = origin + row * (tile + gap)
            draw.rounded_rectangle(
                (left, top, left + tile, top + tile),
                radius=radius,
                fill=LIT if (row, column) == (1, 1) else TILE,
            )
    return image.resize((size, size), Image.LANCZOS)


def backdrop(size):
    """The page color, a touch lighter at the top than at the bottom."""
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
    return column.resize((size, size))


def icon(size):
    """The app icon, with no transparency and square corners (the phone
    rounds them itself)."""
    master = mark(1024, backdrop(1024)).convert("RGB")
    return master if size == 1024 else master.resize((size, size), Image.LANCZOS)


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

    os.makedirs("store", exist_ok=True)
    icon(1024).save("store/icon-1024.png")
    print("store/icon-1024.png")


if __name__ == "__main__":
    main()
