#!/usr/bin/env python3
"""Finds the Sudoku board in a picture of the game screen and prints its
left edge, top edge and side in pixels. (The board is the one big square
on the screen: as wide as the screen less a margin, and as tall as wide,
with an outline lighter than anything round it.)

    python3 find_board.py <screenshot.png>
"""
import sys

import numpy as np
from PIL import Image

image = np.asarray(Image.open(sys.argv[1]).convert("RGB")).astype(int)
height, width, _ = image.shape
# The page behind the board is not one flat color (the rainy theme has a
# window with lights and drops behind everything), so each row is compared
# with its own two ends, where the page shows.
margin = max(2, width // 60)
left_edge = np.median(image[:, :margin], axis=1)[:, None, :]
right_edge = np.median(image[:, width - margin :], axis=1)[:, None, :]
different = (np.abs(image - left_edge).sum(axis=2) > 24) & (
    np.abs(image - right_edge).sum(axis=2) > 24
)

# The tallest stretch of rows that are mostly not page is inside the board
# (a row of shaded cells can break the board in two; either part will do).
busy = different[:, width // 20 : width - width // 20].mean(axis=1) > 0.75
best = (0, 0)
start = None
for y in range(height + 1):
    if y < height and busy[y]:
        if start is None:
            start = y
    elif start is not None:
        if y - start > best[1] - best[0]:
            best = (start, y)
        start = None
if best[1] - best[0] < width // 20:
    raise SystemExit("no board found")
# The board's outline runs down both sides of that stretch.
columns = np.where(different[best[0] : best[1]].mean(axis=0) > 0.75)[0]
left, right = columns[0], columns[-1] + 1
side = right - left

# Its top and bottom are the two lines, lighter than the page and nearly
# as wide as the board, that are one side apart.
inset = side // 12
page = np.minimum(left_edge, right_edge).sum(axis=2)
lighter = image[:, left + inset : right - inset].sum(axis=2) - page > 60
lines = np.where(lighter.mean(axis=1) > 0.9)[0]
top = None
for y in lines:
    if np.any(np.abs(lines - (y + side - 1)) <= max(2, side * 0.02)):
        top = y
        break
if top is None:
    raise SystemExit(f"no square board found ({side} wide)")
print(left, top, side)
