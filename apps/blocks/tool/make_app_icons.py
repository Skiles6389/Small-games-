#!/usr/bin/env python3
"""Resize Block Drop's existing web icon into every iOS AppIcon size.

No redesign — source is web/icons/Icon-512.png (same mark as the home
screen / PWA icons). The App Store 1024 icon is flattened onto the game's
navy background (Apple refuses transparency).

Run from apps/blocks:

    python3 tool/make_app_icons.py
"""
from __future__ import annotations

import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE = os.path.join(ROOT, "web/icons/Icon-512.png")
OUT = os.path.join(ROOT, "ios/Runner/Assets.xcassets/AppIcon.appiconset")
# Match the game's dark navy (web theme-color / splash).
NAVY = (0x0D, 0x16, 0x26, 255)

# (filename, pixel size) — matches Contents.json.
SIZES = [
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


def flatten(src: Image.Image, size: int, *, opaque: bool) -> Image.Image:
    rgba = src.convert("RGBA").resize((size, size), Image.LANCZOS)
    if not opaque:
        return rgba
    bg = Image.new("RGBA", (size, size), NAVY)
    bg.paste(rgba, (0, 0), rgba)
    return bg.convert("RGB")


def main():
    src = Image.open(SOURCE)
    os.makedirs(OUT, exist_ok=True)
    for name, size in SIZES:
        # Only the marketing icon must be opaque RGB.
        opaque = name.startswith("Icon-App-1024")
        flatten(src, size, opaque=opaque).save(
            os.path.join(OUT, name), optimize=True
        )
    print(f"{len(SIZES)} iOS app icons from {os.path.relpath(SOURCE, ROOT)}")


if __name__ == "__main__":
    main()
