# CnG Productions logo

The studio's logo, for every game to use.

| File | What it is | Used for |
| --- | --- | --- |
| `cng_productions_logo.svg` | White on black, as outlines | Anything that needs it sharp at any size |
| `cng_productions_logo.png` | The same, 3156 × 3296 pixels | Where a picture file is wanted |
| `cng_productions_logo_white.svg` | White on nothing, cropped to the artwork, as outlines | The games' web pages |
| `cng_productions_logo_white.png` | The same, 1440 pixels wide | The games' opening screen (`StudioIntro`) and launch screens |

## How it was made

It is the Come n Go Collectibles logo with one change. The big "CnG" mark
with the card in it and the "COME N GO" wordmark are the original artwork,
traced into outlines (so they stay sharp however large they are shown;
the original was a 789 × 824 pixel picture). The bottom line is new: where
the original says "COLLECTIBLES", this says "PRODUCTIONS", with the same
letter height, the same gap between letters and the same dashes either
side. The word is one letter shorter, so the dashes are a little longer
and still end where the wordmark ends.

The new word is set in **Bai Jamjuree Bold** (by Cadson Demak, from Google
Fonts, under the SIL Open Font License 1.1), drawn 9% wider. Of the open
fonts tried it is the closest to the original's lettering; widened, its
letter widths and stroke weight match the original's to within a pixel at
the original's size. The letters are kept in the logo as outlines, so the
font is not needed to show it and is not part of this repository.

`tool/make_studio_logo.py` does all of this, given the original logo and
the font file. Neither is kept here.
