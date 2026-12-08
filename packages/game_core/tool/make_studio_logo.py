#!/usr/bin/env python3
"""Makes the CnG Productions logo from the Come n Go Collectibles logo.

The big "CnG" mark with the card in it and the "COME N GO" wordmark are
the original artwork, traced into smooth outlines so that they stay sharp
at any size. Only the bottom line is new: "PRODUCTIONS" between two
dashes, where the original says "COLLECTIBLES", in the same wide-spaced
style.

    python3 tool/make_studio_logo.py <original logo.jpg> <BaiJamjuree-Bold.ttf>

Needs Python 3 with Pillow, numpy, potracer and fonttools:

    pip install pillow numpy potracer fonttools

The font is Bai Jamjuree Bold (SIL Open Font License 1.1, from Google
Fonts), the closest open match to the original's lettering. Its letters
are drawn 9% wider, which is what it takes to match the original's
letter widths and stroke weight; they are stored in the logo as outlines,
so the font itself is not needed to show it.

Neither the original logo nor the font is kept in this repository. The
script writes, in packages/game_core/assets/branding/:

    cng_productions_logo.svg         white on black, on the original's canvas
    cng_productions_logo_white.svg   white on nothing, cropped to the artwork
    cng_productions_logo.png         the first, 3156 x 3296
    cng_productions_logo_white.png   the second, 1440 wide (what the app shows)

The PNGs are drawn from the same outlines as the SVGs.
"""
import sys

import numpy as np
import potrace
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.pens.boundsPen import BoundsPen
from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFilter

OUT = "assets/branding"

# ---- The original, measured in its own pixels (789 x 824) -----------------

# Everything above this row is kept: the mark and "COME N GO".
KEEP_ABOVE = 650
# The line that is replaced.
CAP_TOP, CAP_BOTTOM = 667.0, 688.0  # the capitals of "COLLECTIBLES"
LETTER_GAP = 23.0  # between one letter's ink and the next
DASH_Y, DASH_THICKNESS = 677.35, 4.7
LINE_LEFT, LINE_RIGHT = 66.0, 732.0  # the outer ends of the two dashes
DASH_GAP = 34.0  # between a dash and the word
WORD = "PRODUCTIONS"
# The font's letters, widened to the original's proportions.
WIDEN = 1.09

# Traced this many times bigger than the original, for smooth outlines.
TRACE_SCALE = 4


def fmt(value):
    return f"{value:.2f}".rstrip("0").rstrip(".")


def trace_original(path):
    """The kept part of the original as SVG path data, in the original's
    own coordinates."""
    image = Image.open(path).convert("L")
    width, height = image.size
    image = image.crop((0, 0, width, KEEP_ABOVE))
    big = image.resize(
        (width * TRACE_SCALE, KEEP_ABOVE * TRACE_SCALE), Image.BICUBIC
    ).filter(ImageFilter.GaussianBlur(TRACE_SCALE * 0.35))
    # (The tracer follows the False pixels, so the white artwork is the
    # False part.)
    bitmap = potrace.Bitmap(np.asarray(big) <= 127)
    curves = bitmap.trace(turdsize=TRACE_SCALE * TRACE_SCALE * 4, alphamax=1.0, opttolerance=0.4)

    def point(p):
        return f"{fmt(p.x / TRACE_SCALE)} {fmt(p.y / TRACE_SCALE)}"

    parts = []
    for curve in curves:
        parts.append(f"M{point(curve.start_point)}")
        for segment in curve.segments:
            if segment.is_corner:
                parts.append(f"L{point(segment.c)}L{point(segment.end_point)}")
            else:
                parts.append(
                    f"C{point(segment.c1)} {point(segment.c2)} {point(segment.end_point)}"
                )
        parts.append("Z")
    return "".join(parts), (width, height)


def word_outlines(font_path):
    """The new word as SVG path data, and where its ink starts and ends."""
    font = TTFont(font_path)
    glyphs = font.getGlyphSet()
    cmap = font.getBestCmap()

    def bounds(char):
        pen = BoundsPen(glyphs)
        glyphs[cmap[ord(char)]].draw(pen)
        return pen.bounds

    cap = bounds("H")[3] - bounds("H")[1]
    scale = (CAP_BOTTOM - CAP_TOP) / cap
    widths = [(bounds(c)[2] - bounds(c)[0]) * scale * WIDEN for c in WORD]
    total = sum(widths) + LETTER_GAP * (len(WORD) - 1)
    left = (LINE_LEFT + LINE_RIGHT) / 2 - total / 2

    parts = []
    x = left
    for char, width in zip(WORD, widths):
        ink_left = bounds(char)[0]

        def place(p, x=x, ink_left=ink_left):
            # Font units go up; the picture's go down.
            return (
                f"{fmt(x + (p[0] - ink_left) * scale * WIDEN)} "
                f"{fmt(CAP_BOTTOM - p[1] * scale)}"
            )

        pen = DecomposingRecordingPen(glyphs)
        glyphs[cmap[ord(char)]].draw(pen)
        for command, points in pen.value:
            if command == "moveTo":
                parts.append("M" + place(points[0]))
            elif command == "lineTo":
                parts.append("L" + place(points[0]))
            elif command == "qCurveTo":
                # TrueType curves: a run of control points with the
                # on-curve points between them left out.
                controls, end = points[:-1], points[-1]
                for index, control in enumerate(controls):
                    if index + 1 < len(controls):
                        nxt = controls[index + 1]
                        mid = ((control[0] + nxt[0]) / 2, (control[1] + nxt[1]) / 2)
                    else:
                        mid = end
                    parts.append(f"Q{place(control)} {place(mid)}")
            elif command == "curveTo":
                parts.append("C" + " ".join(place(p) for p in points))
            elif command == "closePath":
                parts.append("Z")
        x += width + LETTER_GAP
    return "".join(parts), left, left + total


def dashes(word_left, word_right):
    top = DASH_Y - DASH_THICKNESS / 2
    return [
        (LINE_LEFT, top, word_left - DASH_GAP - LINE_LEFT, DASH_THICKNESS),
        (word_right + DASH_GAP, top, LINE_RIGHT - word_right - DASH_GAP, DASH_THICKNESS),
    ]


def svg(view, artwork, word, rects, background):
    x, y, width, height = view
    lines = [
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{fmt(x)} {fmt(y)} {fmt(width)} {fmt(height)}" role="img" aria-label="CnG Productions">',
        "  <title>CnG Productions</title>",
    ]
    if background:
        lines.append(
            f'  <rect x="{fmt(x)}" y="{fmt(y)}" width="{fmt(width)}" height="{fmt(height)}" fill="#000"/>'
        )
    lines.append('  <g fill="#fff">')
    lines.append(f'    <path fill-rule="evenodd" d="{artwork}"/>')
    lines.append(f'    <path d="{word}"/>')
    for rx, ry, rw, rh in rects:
        lines.append(
            f'    <rect x="{fmt(rx)}" y="{fmt(ry)}" width="{fmt(rw)}" height="{fmt(rh)}"/>'
        )
    lines += ["  </g>", "</svg>", ""]
    return "\n".join(lines)


# ---- Drawing the same outlines as a PNG (no browser needed) ----------------


def flatten(path_data, steps=12):
    """SVG path data (M, L, Q, C, Z with absolute coordinates) as a list of
    closed polygons."""
    import re

    tokens = re.findall(r"[MLQCZ]|-?\d+(?:\.\d+)?", path_data)
    polygons, current, at = [], [], 0
    position = (0.0, 0.0)

    def take(count):
        nonlocal at
        values = [float(t) for t in tokens[at : at + count]]
        at += count
        return [(values[i], values[i + 1]) for i in range(0, count, 2)]

    while at < len(tokens):
        command = tokens[at]
        at += 1
        if command == "M":
            if current:
                polygons.append(current)
            (position,) = take(2)
            current = [position]
        elif command == "L":
            (position,) = take(2)
            current.append(position)
        elif command == "Q":
            control, end = take(4)
            for step in range(1, steps + 1):
                t = step / steps
                current.append(
                    tuple(
                        (1 - t) ** 2 * position[k]
                        + 2 * (1 - t) * t * control[k]
                        + t * t * end[k]
                        for k in (0, 1)
                    )
                )
            position = end
        elif command == "C":
            c1, c2, end = take(6)
            for step in range(1, steps + 1):
                t = step / steps
                current.append(
                    tuple(
                        (1 - t) ** 3 * position[k]
                        + 3 * (1 - t) ** 2 * t * c1[k]
                        + 3 * (1 - t) * t * t * c2[k]
                        + t**3 * end[k]
                        for k in (0, 1)
                    )
                )
            position = end
        elif command == "Z":
            if current:
                polygons.append(current)
            current = []
    if current:
        polygons.append(current)
    return polygons


def render(view, artwork, word, rects, pixels_wide, background):
    """The logo as an image `pixels_wide` across: white, on black or on
    nothing."""
    x, y, width, height = view
    oversample = 3
    scale = pixels_wide * oversample / width
    size = (round(width * scale), round(height * scale))
    mask = Image.new("L", size, 0)

    def to_pixels(polygon):
        return [((px - x) * scale, (py - y) * scale) for px, py in polygon]

    # Even-odd fill: every outline flips what is inside it (the holes in
    # letters are outlines inside outlines).
    for polygon in flatten(artwork) + flatten(word):
        layer = Image.new("L", size, 0)
        ImageDraw.Draw(layer).polygon(to_pixels(polygon), fill=255)
        mask = Image.fromarray(np.asarray(mask) ^ np.asarray(layer))
    draw = ImageDraw.Draw(mask)
    for rx, ry, rw, rh in rects:
        draw.rectangle(
            ((rx - x) * scale, (ry - y) * scale, (rx + rw - x) * scale, (ry + rh - y) * scale),
            fill=255,
        )
    mask = mask.resize(
        (pixels_wide, round(pixels_wide * height / width)), Image.LANCZOS
    )
    if background:
        return mask.convert("RGB")
    white = Image.new("RGBA", mask.size, (255, 255, 255, 0))
    white.putalpha(mask)
    return white


def main():
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    original, font = sys.argv[1], sys.argv[2]
    artwork, (width, height) = trace_original(original)
    word, word_left, word_right = word_outlines(font)
    rects = dashes(word_left, word_right)

    # The artwork's own box: from the mark's top to the capitals' foot,
    # between the mark's sides, with a little air round it.
    xs = [p[0] for polygon in flatten(artwork) for p in polygon]
    ys = [p[1] for polygon in flatten(artwork) for p in polygon]
    margin = 14.0
    tight = (
        min(xs) - margin,
        min(ys) - margin,
        max(xs) - min(xs) + 2 * margin,
        CAP_BOTTOM - min(ys) + 2 * margin,
    )
    full = (0.0, 0.0, float(width), float(height))

    with open(f"{OUT}/cng_productions_logo.svg", "w") as file:
        file.write(svg(full, artwork, word, rects, background=True))
    with open(f"{OUT}/cng_productions_logo_white.svg", "w") as file:
        file.write(svg(tight, artwork, word, rects, background=False))
    render(full, artwork, word, rects, width * 4, background=True).save(
        f"{OUT}/cng_productions_logo.png", optimize=True
    )
    render(tight, artwork, word, rects, 1440, background=False).save(
        f"{OUT}/cng_productions_logo_white.png", optimize=True
    )
    print(f"word from x={word_left:.1f} to {word_right:.1f}; dashes {rects}")
    print(f"artwork box {tight}")


if __name__ == "__main__":
    main()
