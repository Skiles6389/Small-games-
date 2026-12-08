#!/usr/bin/env python3
"""Turns the raw pictures from capture.mjs into the App Store screenshots:
each one on the game's rainy blue-grey background, a little smaller, with
rounded corners and a caption above it.

    python3 compose.py <folder of raw pictures> <folder for the screenshots> <bold font.ttf> <regular font.ttf>

The result is exactly the sizes App Store Connect asks for: 1320 x 2868
(6.9") and 1284 x 2778 (6.5"), as PNG files with no transparency.

Any clean sans-serif font will do for the captions. (Inter SemiBold and
Inter Regular were used; Roboto, which the game itself uses, is in the
Flutter SDK under bin/cache/artifacts/material_fonts/.)
"""
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFont

# The pictures, in the order they go on the App Store page, with the
# caption and the smaller line under it.
SHOTS = [
    ("1-game", "Sudoku for a rainy day", "Soft rain to watch and listen to"),
    ("2-home", "A new puzzle every day", "Keep your daily streak going"),
    ("3-hint", "A hint when you're stuck", "Notes, auto notes and undo, too"),
    ("4-rewards", "Streaks earn rewards", "Free hints, freezes and new themes"),
    ("5-theme", "Five gentle color themes", "Rainy, Midnight, Forest, Dusk, Ember"),
    ("6-solved", "Beat your best time", "Four levels, from Easy to Expert"),
]
SIZES = {"6.9": (1320, 2868), "6.5": (1284, 2778)}

# The colors of the game's rainy theme (see CalmColors.rain in game_core).
TOP = (0x2E, 0x3B, 0x48)
BOTTOM = (0x18, 0x20, 0x29)
TITLE = (0xF1, 0xF5, 0xF8)
SUBTITLE = (0xA9, 0xB6, 0xC3)
ACCENT = (0x8C, 0xCB, 0xF2)
FRAME = (0x46, 0x56, 0x66)
RAIN = (0xDC, 0xEB, 0xF7)


def backdrop(width, height):
    """A rainy sky: lighter at the top, with fine rain falling a little
    aslant. The same rain every time."""
    column = Image.new("RGB", (1, height))
    for y in range(height):
        t = y / (height - 1)
        column.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(TOP, BOTTOM)))
    sky = column.resize((width, height)).convert("RGBA")
    rain = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    draw = ImageDraw.Draw(rain)
    chance = random.Random(7)
    unit = width / 1320
    for _ in range(150):
        x = chance.uniform(-0.05, 1.1) * width
        y = chance.uniform(-0.05, 1.0) * height
        length = chance.uniform(50, 120) * unit
        color = RAIN + (round(255 * chance.uniform(0.05, 0.13)),)
        draw.line([(x, y), (x - length * 0.11, y + length)], fill=color, width=max(2, round(4 * unit)))
    return Image.alpha_composite(sky, rain).convert("RGB")


def compose(raw, size, title, subtitle, bold, regular):
    width, height = size
    canvas = backdrop(width, height)
    draw = ImageDraw.Draw(canvas)
    unit = width / 1320

    # The caption: a short accent bar, the title, and a line under it.
    title_font = ImageFont.truetype(bold, round(98 * unit))
    subtitle_font = ImageFont.truetype(regular, round(50 * unit))
    # (Shrinks a title that would not fit the width.)
    while draw.textlength(title, font=title_font) > width - 140 * unit:
        title_font = ImageFont.truetype(bold, title_font.size - 2)
    bar = (round(96 * unit), round(10 * unit))
    y = round(150 * unit)
    draw.rounded_rectangle(
        ((width - bar[0]) / 2, y, (width + bar[0]) / 2, y + bar[1]), radius=bar[1] / 2, fill=ACCENT
    )
    y += round(56 * unit)
    draw.text((width / 2, y), title, font=title_font, fill=TITLE, anchor="mt")
    y += round(140 * unit)
    draw.text((width / 2, y), subtitle, font=subtitle_font, fill=SUBTITLE, anchor="mt")

    # The screen itself, with rounded corners and a thin frame, standing on
    # the bottom edge.
    screen_top = round(500 * unit)
    margin_bottom = round(64 * unit)
    scale = (height - screen_top - margin_bottom) / raw.height
    shown = raw.convert("RGB").resize((round(raw.width * scale), round(raw.height * scale)), Image.LANCZOS)
    left = (width - shown.width) // 2
    radius = round(72 * unit)
    border = max(3, round(5 * unit))
    draw.rounded_rectangle(
        (left - border, screen_top - border, left + shown.width + border, screen_top + shown.height + border),
        radius=radius + border,
        fill=FRAME,
    )
    mask = Image.new("L", shown.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, shown.width, shown.height), radius=radius, fill=255)
    canvas.paste(shown, (left, screen_top), mask)
    return canvas


def main():
    if len(sys.argv) != 5:
        raise SystemExit(__doc__)
    raw_dir, out_dir, bold, regular = sys.argv[1:]
    os.makedirs(out_dir, exist_ok=True)
    for name, size in SIZES.items():
        for index, (shot, title, subtitle) in enumerate(SHOTS, start=1):
            raw = Image.open(f"{raw_dir}/{name}/{shot}.png")
            assert raw.size == size, f"{shot}: {raw.size}, expected {size}"
            picture = compose(raw, size, title, subtitle, bold, regular)
            assert picture.size == size and picture.mode == "RGB"
            path = f"{out_dir}/sudoku-store-{name}-{index}.png"
            picture.save(path, optimize=True)
            print(path, picture.size)


if __name__ == "__main__":
    main()
