#!/usr/bin/env python3
"""Paint a simple launch logo (ace on felt) into Android drawable folders."""
from __future__ import annotations

import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from make_app_icons import draw_icon  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

SIZES = [
    ("drawable-mdpi", 48),
    ("drawable-hdpi", 72),
    ("drawable-xhdpi", 96),
    ("drawable-xxhdpi", 144),
    ("drawable-xxxhdpi", 192),
]


def main() -> None:
    for folder, size in SIZES:
        path = os.path.join(
            ROOT, "android/app/src/main/res", folder, "launch_logo.png"
        )
        os.makedirs(os.path.dirname(path), exist_ok=True)
        draw_icon(size).save(path, "PNG")
        print("wrote", path)
        splash = os.path.join(
            ROOT, "android/app/src/main/res", folder, "launch_splash_icon.png"
        )
        draw_icon(size).save(splash, "PNG")
        print("wrote", splash)


if __name__ == "__main__":
    main()
