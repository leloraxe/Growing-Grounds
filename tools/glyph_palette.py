#!/usr/bin/env python3
"""Rewrite the grey glyph pictures of a folder (assets/glyphs, assets/glyphs/card) as 8-bit palette PNGs with an
alpha per palette entry: about 2.4 MB down to 1.65 MB for the 76 pictures, which load through
ImportFileAsTexture2D like the palette PNGs of assets/colors. Quantised by libimagequant (Pillow's
Quantize.LIBIMAGEQUANT), no dithering. Prints each picture's error against the original in the values the screen
blends (grey x alpha, and alpha; 0..255): the 99.9th percentile and the mean. Refuses a picture that is not grey
or whose 99.9th percentile passes 8. Run it again after a glyph picture changes (tools/make_card_glyphs.sh does,
for the cards)."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

LIMIT = 8.0


def convert(path):
    im = Image.open(path).convert('RGBA')
    a = np.asarray(im).astype(float)
    if not (np.array_equal(a[..., 0], a[..., 1]) and np.array_equal(a[..., 0], a[..., 2])):
        raise SystemExit(f'{path}: not grey')
    q = im.quantize(256, method=Image.Quantize.LIBIMAGEQUANT, dither=Image.Dither.NONE)
    r = np.asarray(q.convert('RGBA')).astype(float)
    err = np.maximum(np.abs(a[..., 0] * a[..., 3] - r[..., 0] * r[..., 3]) / 255, np.abs(a[..., 3] - r[..., 3]))
    p999, mean = float(np.percentile(err, 99.9)), float(err.mean())
    if p999 > LIMIT:
        raise SystemExit(f'{path}: error {p999:.1f} over {LIMIT}')
    q.save(path, optimize=True)
    return p999, mean


if __name__ == '__main__':
    for folder in sys.argv[1:]:
        for p in sorted(Path(folder).glob('*.png')):
            if Image.open(p).mode == 'P':
                continue                     # already a palette: converting again would only add error
            p999, mean = convert(p)
            print(f'{p999:4.1f} {mean:5.2f}  {p}')
