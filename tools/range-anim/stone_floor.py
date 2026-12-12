#!/usr/bin/env python3
"""Lay the game's stone foundation as the floor of the range animation (page.html?floor=...).

PK, 2026-12-11: the floor behind the line is a real Palworld floor, not the mod's backdrop, and he chose rock. The
picture is the top face of the stone foundation, cut from its own base colour texture
(Pal/Content/Pal/Model/Prop/Architecture/Architecture_Stone/Material/T_Stone_Floor_B, DXT1 2048), as it comes out of
the game files: no tint, no retouch. Foundations side by side, one corner on the wave's origin (bottom-left), seen
tilted as the ground is in game (laid flat and straight from above, it read as a wall). Drawn twice the size, then
reduced, so the far rows do not shimmer. Extracting the texture: GROWING-GROUNDS.md (CUE4Parse from Paladium, .local,
not in git).

Usage: python3 tools/range-anim/stone_floor.py [texture.png] [--tile 300] [--tilt 2.0]   (--tilt 0: flat, from above)
"""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
TEXTURE = ROOT / ".local/floor-textures-20261211/T_Stone_Floor_B.png"
OUT = ROOT / ".local/range-anim/stone-floor.png"
FACE = (18, 1374, 662, 2018)   # the foundation's top face in the 2048 texture, inside its padded edge
SIZE = (1280, 720)             # the page's canvas
DEPTH = 1500                   # how much ground the tilted view shows, in tile pixels before reduction


def perspective(out, into):
    """PIL's eight perspective coefficients sending the output corners `out` to the input points `into`."""
    rows, right = [], []
    for (x, y), (u, v) in zip(out, into):
        rows += [[x, y, 1, 0, 0, 0, -u * x, -u * y], [0, 0, 0, x, y, 1, -v * x, -v * y]]
        right += [u, v]
    return np.linalg.solve(np.array(rows, float), np.array(right, float)).tolist()


def lay(texture, tile, size, corner_x):
    """Foundations side by side, rows up from the bottom edge, one corner at (corner_x, bottom)."""
    face = texture.crop(FACE).resize((tile, tile), Image.LANCZOS)
    ground = Image.new("RGB", size)
    for top in range(size[1] - tile, -tile, -tile):
        for left in range(corner_x % tile - tile, size[0], tile):
            ground.paste(face, (left, top))
    return ground


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("texture", nargs="?", type=Path, default=TEXTURE)
    parser.add_argument("--tile", type=int, default=300)
    parser.add_argument("--tilt", type=float, default=2.0, help="far edge width over near edge width; 0: flat")
    args = parser.parse_args()

    texture = Image.open(args.texture).convert("RGB")
    if texture.size != (2048, 2048):
        raise SystemExit(f"{args.texture}: {texture.size}, expected the 2048 texture the face box was read from")
    w, h = SIZE
    if args.tilt:
        # The ground as a wide strip of foundations, then seen at an angle: the near edge fills the frame's width,
        # the far edge shows `tilt` times as much. A foundation corner stays on the frame's bottom-left corner.
        ground_w = int(w * args.tilt) + 4 * args.tile
        ground = lay(texture, args.tile, (ground_w, DEPTH), (ground_w - w) // 2)
        middle, k = ground_w / 2, 2   # drawn at twice the size, reduced after
        out = [(0, 0), (w * k, 0), (w * k, h * k), (0, h * k)]
        into = [(middle - args.tilt * w / 2, 0), (middle + args.tilt * w / 2, 0), (middle + w / 2, DEPTH),
                (middle - w / 2, DEPTH)]
        floor = ground.transform((w * k, h * k), Image.PERSPECTIVE, perspective(out, into), Image.BICUBIC)
        floor = floor.resize(SIZE, Image.LANCZOS)
    else:
        floor = lay(texture, args.tile, SIZE, 0)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    floor.save(OUT)
    print(OUT)


if __name__ == "__main__":
    main()
