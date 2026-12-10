#!/usr/bin/env python3
"""Writes every size of the Minefield app icon, and the studio launch logo.

The 1024×1024 master icon is a crop of the original HeroSea scene (same
detail as the home picture, brighter palette), rendered by
`flutter test test/render_icon_test.dart`. This script resizes it for iOS,
Android and the web. The launch screen still shows the studio's CnG
Productions logo on black (same as Sudoku / StudioIntro).

Run from apps/minesweeper (needs Pillow):

    flutter test test/render_icon_test.dart
    python3 tool/make_icons.py
"""
from __future__ import annotations

import json
import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MASTER = os.path.join(ROOT, "store/icon-1024.png")
STUDIO_LOGO = os.path.normpath(
    os.path.join(
        ROOT,
        "../../packages/game_core/assets/branding/cng_productions_logo_white.png",
    )
)
LAUNCH_LOGO_WIDTH = 240
SPLASH_CANVAS = 288
SPLASH_LOGO_WIDTH = 146


def icon(size: int, master: Image.Image) -> Image.Image:
    image = master if size == 1024 else master.resize((size, size), Image.LANCZOS)
    return image.convert("RGB")


def main():
    os.chdir(ROOT)
    if not os.path.exists(MASTER):
        raise SystemExit(
            "Missing store/icon-1024.png. Run first:\n"
            "  flutter test test/render_icon_test.dart"
        )
    master = Image.open(MASTER).convert("RGBA")

    icons = "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    with open(f"{icons}/Contents.json") as file:
        entries = json.load(file)["images"]
    for entry in entries:
        points = float(entry["size"].split("x")[0])
        scale = int(entry["scale"].rstrip("x"))
        pixels = round(points * scale)
        icon(pixels, master).save(f"{icons}/{entry['filename']}")
    print(f"{len({e['filename'] for e in entries})} iOS icons")

    logo = Image.open(STUDIO_LOGO).convert("RGBA")

    def studio_logo(width: int) -> Image.Image:
        return logo.resize(
            (width, round(width * logo.height / logo.width)), Image.LANCZOS
        )

    launch = "ios/Runner/Assets.xcassets/LaunchImage.imageset"
    for scale, name in (
        (1, "LaunchImage.png"),
        (2, "LaunchImage@2x.png"),
        (3, "LaunchImage@3x.png"),
    ):
        studio_logo(LAUNCH_LOGO_WIDTH * scale).save(
            f"{launch}/{name}", optimize=True
        )
    print("3 iOS launch images (studio logo)")

    densities = (
        ("mdpi", 1),
        ("hdpi", 1.5),
        ("xhdpi", 2),
        ("xxhdpi", 3),
        ("xxxhdpi", 4),
    )
    for folder, scale in densities:
        icon(round(48 * scale), master).save(
            f"android/app/src/main/res/mipmap-{folder}/ic_launcher.png"
        )
        drawable = f"android/app/src/main/res/drawable-{folder}"
        os.makedirs(drawable, exist_ok=True)
        studio_logo(round(LAUNCH_LOGO_WIDTH * scale)).save(
            f"{drawable}/launch_logo.png", optimize=True
        )
        canvas = Image.new(
            "RGBA", (round(SPLASH_CANVAS * scale),) * 2, (0, 0, 0, 0)
        )
        small = studio_logo(round(SPLASH_LOGO_WIDTH * scale))
        canvas.paste(
            small,
            ((canvas.width - small.width) // 2, (canvas.height - small.height) // 2),
            small,
        )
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
        icon(pixels, master).save(name, optimize=True)
    print(f"{len(web)} web icons")

    icon(1024, master).save("store/icon-1024.png")
    print("store/icon-1024.png")


if __name__ == "__main__":
    main()
