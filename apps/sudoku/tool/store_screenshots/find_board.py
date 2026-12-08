#!/usr/bin/env python3
"""Finds the Sudoku board in a picture of the game screen and prints its
left edge, top edge and side in pixels. (The board is the one big square
on the screen: as wide as the screen less a margin, and as tall as wide.)

    python3 find_board.py <screenshot.png>
"""
import sys

import numpy as np
from PIL import Image

image = np.asarray(Image.open(sys.argv[1]).convert("RGB")).astype(int)
height, width, _ = image.shape
background = image[height // 2, 2]  # the page color, at the very edge
different = np.abs(image - background).sum(axis=2) > 24
# Rows that are mostly not background, between the margins.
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
top, bottom = best
columns = np.where(different[top:bottom].mean(axis=0) > 0.75)[0]
left, right = columns[0], columns[-1] + 1
side = right - left
if abs((bottom - top) - side) > side * 0.06:
    raise SystemExit(f"no square board found ({side} wide, {bottom - top} tall)")
print(left, top, side)
