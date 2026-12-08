# App Store screenshots for Sudoku

Two steps: take pictures of the game, then put captions on them.

The pictures are taken from the **web build** of the game in a headless
Chrome, at the exact sizes of the two iPhones App Store Connect asks for.
The web build is the same Flutter code as the iPhone app, so the screens
are the same. The only thing the web build shows that an iPhone does not
is its placeholder ads, so the pictures are taken with ads removed.

```bash
# From apps/sudoku. Needs Node, Chrome, and Python 3 with Pillow and numpy.
flutter build web --release
(cd build/web && python3 -m http.server 8090) &

cd tool/store_screenshots
npm install
node capture.mjs http://localhost:8090/ /tmp/sudoku-raw
python3 compose.py /tmp/sudoku-raw /tmp/sudoku-store Inter-SemiBold.ttf Inter-Regular.ttf
```

`CHROME=/path/to/chrome` picks another Chrome than `/usr/local/bin/google-chrome`.

The result is twelve PNG files, `sudoku-store-6.9-1.png` to `-6.png`
(1320 × 2868) and `sudoku-store-6.5-1.png` to `-6.png` (1284 × 2778), in
the order they go on the App Store page. They are not kept in this
repository: upload them to App Store Connect, and make them again
whenever the game's look changes.

What each file is, and its caption, is at the top of `compose.py`.
`capture.mjs` also takes a picture of the opening screen (`0-opening.png`),
which is not for the store.
