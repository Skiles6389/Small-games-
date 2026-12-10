#!/usr/bin/env python3
"""Resize the shared CnG Productions logo into Block Drop's launch screens.

Uses the same asset and sizes as Sudoku / Minefield (StudioIntro.logoWidth = 240).
Run from apps/blocks:

    python3 tool/make_launch_logo.py
"""
from __future__ import annotations

import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STUDIO_LOGO = os.path.join(
    ROOT,
    "../../packages/game_core/assets/branding/cng_productions_logo_white.png",
)
LAUNCH_LOGO_WIDTH = 240
SPLASH_CANVAS = 288
SPLASH_LOGO_WIDTH = 146


def main():
    logo = Image.open(STUDIO_LOGO).convert("RGBA")

    def studio_logo(width: int) -> Image.Image:
        return logo.resize(
            (width, round(width * logo.height / logo.width)), Image.LANCZOS
        )

    launch = os.path.join(
        ROOT, "ios/Runner/Assets.xcassets/LaunchImage.imageset"
    )
    for scale, name in (
        (1, "LaunchImage.png"),
        (2, "LaunchImage@2x.png"),
        (3, "LaunchImage@3x.png"),
    ):
        studio_logo(LAUNCH_LOGO_WIDTH * scale).save(
            os.path.join(launch, name), optimize=True
        )
    print("3 iOS launch images")

    densities = (("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4))
    for folder, scale in densities:
        drawable = os.path.join(
            ROOT, f"android/app/src/main/res/drawable-{folder}"
        )
        os.makedirs(drawable, exist_ok=True)
        studio_logo(round(LAUNCH_LOGO_WIDTH * scale)).save(
            os.path.join(drawable, "launch_logo.png"), optimize=True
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
        canvas.save(os.path.join(drawable, "launch_splash_icon.png"), optimize=True)
    print("5 Android launch logos, 5 Android 12 splash icons")


if __name__ == "__main__":
    main()
