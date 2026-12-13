"""Build the base-colour textures of Growing Grounds from the game's own Palbox emissive maps.

Each map becomes one grey palette PNG: pixel = the map's brightness (its brightest channel), palette entry i =
(i, i, i). The mod makes a colour at run time by rewriting that palette (src/colors.lua), so a colour costs no file
in the package. Prism cannot be a palette (its hue follows the texture's U), so its three maps ship whole, as JPEG
(quality 85: smooth colour, a third of the PNG; the game reads a file by its content). The grey PNGs here are saved with
PIL's optimiser; the shipped ones were recompressed further, without loss, by a stronger tool (still palette, PLTE first).

Usage: python3 -I tools/base_colors.py <folder with T_PalBoxBase_E.png, T_PalBoxScreen_E.png, T_PalSphere_E.png>
The source maps are the game's, decoded with the colorful-base pkgdump tool (.local/colorful-base-20261212).
"""
import colorsys
import pathlib
import sys

import numpy as np
from PIL import Image

MAPS = {'base': 'T_PalBoxBase_E.png', 'screen': 'T_PalBoxScreen_E.png', 'sphere': 'T_PalSphere_E.png'}
OUT = pathlib.Path(__file__).resolve().parent.parent / 'assets' / 'colors'


def brightness(path):
    rgb = np.asarray(Image.open(path).convert('RGB'))
    return rgb.max(axis=2).astype(np.uint8)


def grey_palette(value):
    image = Image.fromarray(value, 'L').convert('P')
    image.putpalette([c for i in range(256) for c in (i, i, i)])
    image.putdata(value.reshape(-1).tolist())   # index = brightness, whatever convert() chose
    return image


def prism(value):
    h, w = value.shape
    u = np.linspace(0, 1, w, endpoint=False, dtype=np.float32)[None, :].repeat(h, 0)
    v = np.linspace(0, 1, h, endpoint=False, dtype=np.float32)[:, None].repeat(w, 1)
    hue = (u * 2 + v * 0.5) % 1
    rgb = np.stack(np.vectorize(colorsys.hsv_to_rgb, otypes=[np.float32] * 3)(hue, 0.85, 1.0), -1)
    out = (value[..., None].astype(np.float32) * rgb + 0.5).clip(0, 255).astype(np.uint8)
    return Image.fromarray(out, 'RGB')


def main(source):
    OUT.mkdir(parents=True, exist_ok=True)
    for name, file in MAPS.items():
        value = brightness(pathlib.Path(source) / file)
        grey_palette(value).save(OUT / f'palbox-{name}.png', optimize=True)
        prism(value).save(OUT / f'prism-{name}.jpg', quality=85, optimize=True)
        print(name, value.shape, (OUT / f'palbox-{name}.png').stat().st_size, (OUT / f'prism-{name}.jpg').stat().st_size)


if __name__ == '__main__':
    main(sys.argv[1])
