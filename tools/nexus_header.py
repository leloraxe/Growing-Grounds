#!/usr/bin/env python3
"""Draw the Nexus header (1300 x 372): no text, the motif on the right (PUBLICATION.md, the Nexus header trap).

The motif is the icon's gem inside the boundary it grows into: nested diamonds around the Base Level gem.
The source of the header of 2026-11-10 is lost; this redraws it from measurements of that PNG
(`--slate` gives it back, within a level or two per pixel, as a check). The ground is the cards' bluish green
(settings_board.BG_*, PK 2026-12-09: "Yes, header too").

Usage: python3 tools/nexus_header.py [--slate]   -> assets/identity/header.svg and header-1300.png
"""
import argparse
import subprocess
from pathlib import Path

import settings_board

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/identity"
W, H = 1300, 372
CX, CY = 900, 150            # the gem's centre
INNER, OUTER = 67.5, 136     # half-diagonals of the two bright diamonds
STEP = OUTER / 10            # spacing of the thin lines, inside and outside
GEM = 37
TURQ, MINT = "#1ee8c2", "#9af5de"
FACES = ("#35dabd", "#74f2d8", "#06957c", "#14b89b")   # top-left, top-right, bottom-left, bottom-right, as the icon
SLATE = ("#49627c", "#293e54", "#0c1c2b")


def diamond(h):
    return f"M{CX} {CY - h:g}L{CX + h:g} {CY}L{CX} {CY + h:g}L{CX - h:g} {CY}Z"


def svg(ground):
    inside, middle, outside = ground
    o = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">',
         "<title>Growing Grounds — Nexus header</title>",
         f'<defs><radialGradient id="ground" cx="0.725" cy="0.35" r="0.85"><stop offset="0" stop-color="{inside}"/>'
         f'<stop offset="0.52" stop-color="{middle}"/><stop offset="1" stop-color="{outside}"/></radialGradient></defs>',
         f'<rect width="{W}" height="{H}" fill="url(#ground)"/>']
    # Thin lines outside the boundary, fading out.
    for k in range(1, 10):
        o.append(f'<path d="{diamond(OUTER + STEP * k)}" fill="none" stroke="{TURQ}" stroke-width="2" '
                 f'stroke-opacity="{0.40 * (1 - (k - 1) / 9):.3f}"/>')
    # The boundary and the inner diamond, each darkening the ground inside it.
    o.append(f'<path d="{diamond(OUTER)}" fill="{outside}" fill-opacity="0.38"/>')
    o.append(f'<path d="{diamond(INNER)}" fill="{outside}" fill-opacity="0.52"/>')
    for k in range(1, 5):
        o.append(f'<path d="{diamond(INNER + STEP * k)}" fill="none" stroke="{TURQ}" stroke-width="2" stroke-opacity="0.62"/>')
    o.append(f'<path d="{diamond(OUTER)}" fill="none" stroke="{MINT}" stroke-width="3.5" stroke-opacity="0.95"/>')
    o.append(f'<path d="{diamond(INNER)}" fill="none" stroke="{MINT}" stroke-width="3.5"/>')
    tl, tr, bl, br = FACES
    o += [f'<path d="M{CX} {CY}L{CX} {CY - GEM}L{CX - GEM} {CY}Z" fill="{tl}"/>',
          f'<path d="M{CX} {CY}L{CX} {CY - GEM}L{CX + GEM} {CY}Z" fill="{tr}"/>',
          f'<path d="M{CX} {CY}L{CX - GEM} {CY}L{CX} {CY + GEM}Z" fill="{bl}"/>',
          f'<path d="M{CX} {CY}L{CX + GEM} {CY}L{CX} {CY + GEM}Z" fill="{br}"/>',
          "</svg>"]
    return "\n".join(o) + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--slate", action="store_true", help="the old slate ground, to compare with the header of 2026-11-10")
    parser.add_argument("--out", type=Path, default=OUT)
    args = parser.parse_args()
    ground = SLATE if args.slate else (settings_board.BG_IN, settings_board.BG_MID, settings_board.BG_OUT)
    args.out.mkdir(parents=True, exist_ok=True)
    path = args.out / "header.svg"
    path.write_text(svg(ground))
    subprocess.run(["rsvg-convert", "-o", str(args.out / "header-1300.png"), str(path)], check=True)
    print(args.out / "header-1300.png")


if __name__ == "__main__":
    main()
