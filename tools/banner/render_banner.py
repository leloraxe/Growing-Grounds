"""Render the Growing Grounds banner from tools/banner/banner.json, the one place where its values live.

PK, 2026-12-11: "make it like a website or a script which you can render and change anything, do not generate it on
the go". So: every text, colour, size, timing and animation amount is read from the spec; this file only draws. The
same spec gives the still banner, every animation frame, the GIF, the animated WebP and a preview page with a frame
slider and the spec beside it.

Layout (PK, 2026-12-11): the GG mark beside the title, both centred; the subtitle under them over two thirds of
their width, "ultimate" in the accent; a row of the mod's white reward icons; under it, in the accent, the bonus of
the selected icon. Animation: the backdrop (PK's clearing) pans centre, left, right, centre, a shine crosses the mark and title, the icons are
selected one by one and each one moves while selected (range stretches out, the chest opens, the Palbox brings new
slots and moves the prior ones back, the torch's fire moves, the structure's + heals, the EXP chevron leaves at the
top while a new one comes from the bottom with +XP).

Usage, from the mod folder:
  python3 tools/banner/render_banner.py                 everything: still, frames, GIF, WebP, preview
  python3 tools/banner/render_banner.py --still          the still only
  python3 tools/banner/render_banner.py --frames 12 40   only these frames (to check a moment)
  python3 tools/banner/render_banner.py --spec tools/banner/banner-glance.json   the same from another spec (a draft)
Needs rsvg-convert, magick, ffmpeg and Pillow, as the other showcase tools. Runs on 3 cores at most (PK at the machine).
"""
from __future__ import annotations

import argparse
import base64
import html
import json
import math
import re
import subprocess
import xml.etree.ElementTree as ET
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SPEC_PATH = ROOT / "tools/banner/banner.json"
TEMPLATE = ROOT / "assets/showcase/source/legacy-20261110/banner-1920.svg"
SVG = "http://www.w3.org/2000/svg"


# ---------------------------------------------------------------------------- spec and fixed pieces

def load(path=SPEC_PATH):
    spec = json.loads(Path(path).read_text())
    tpl = TEMPLATE.read_text()
    # The template's mark shadow takes the cards' bluish green, as on every board (tools/settings_board.py).
    import sys
    sys.path.insert(0, str(ROOT / "tools"))
    import settings_board as sb
    import showcase_refresh as sr
    for old, new in (("#49627c", sb.BG_IN), ("#293e54", sb.BG_MID), ("#0c1c2b", sb.BG_OUT)):
        tpl = tpl.replace(old, new)
    kids = list(ET.fromstring(tpl))
    if len(kids) != 21:
        raise SystemExit("The banner template changed: check the mark (children 4-10) and the title (11-13).")

    def part(rng):
        return "".join(ET.tostring(kids[i], encoding="unicode") for i in rng).replace("ns0:", "").replace(' xmlns:ns0="%s"' % SVG, "")

    spec["_mark"], spec["_word"] = part(range(4, 11)), part(range(11, 14))
    spec["_corners"] = sr.card_corners(spec["canvas"]["width"], spec["canvas"]["height"])[0]
    spec["_backdrop"] = "data:image/png;base64," + base64.b64encode((ROOT / spec["backdrop"]["file"]).read_bytes()).decode()
    return spec


def white(svg):
    return re.sub(r'(fill|stroke)="#[0-9a-fA-F]{3,6}"', r'\1="#ffffff"', svg)


def ease(x):
    x = min(1.0, max(0.0, x))
    return x * x * (3 - 2 * x)


def bump(p, n=1):
    return 0.5 - 0.5 * math.cos(2 * math.pi * n * p) if 0 < p < 1 else 0.0


# ---------------------------------------------------------------------------- layout

def layout(spec, line):
    W, H = spec["canvas"]["width"], spec["canvas"]["height"]
    t, s, i, ln = spec["title"], spec["subtitle"], spec["icons"], spec["line"]
    wh, ww = t["wordBox"][3] * t["scale"], t["wordBox"][2] * t["scale"]
    ms = wh / t["markBox"][3]                                   # the mark as tall as the title's two lines
    mw = t["markBox"][2] * ms
    group = mw + t["markGap"] + ww
    n = len(i["list"])
    row = n * i["size"] + (n - 1) * i["gap"]
    total = wh + s["gapAbove"] + s["size"] + i["gapAbove"] + i["size"] + ((ln["gapAbove"] + ln["size"]) if line else 0)
    top = (H - total) / 2
    x0 = (W - group) / 2
    L = {"W": W, "H": H, "top": top, "x0": x0, "wh": wh, "group": group,
         "markT": f"translate({x0 - t['markBox'][0]*ms:.2f} {top - t['markBox'][1]*ms:.2f}) scale({ms:.5f})",
         "wordT": f"translate({x0 + mw + t['markGap'] - t['wordBox'][0]*t['scale']:.2f} {top - t['wordBox'][1]*t['scale']:.2f}) scale({t['scale']})",
         "subY": top + wh + s["gapAbove"] + s["size"] * 0.78, "subW": round(group * s["widthOfTitle"]),
         "iconY": top + wh + s["gapAbove"] + s["size"] + i["gapAbove"], "iconX": (W - row) / 2}
    L["lineY"] = L["iconY"] + i["size"] + ln["gapAbove"] + ln["size"] * 0.78
    return L


# ---------------------------------------------------------------------------- icons, in their 24-unit boxes (shapes of assets/*.svg)
# p is 0 when idle and runs 0..1 through the icon's selection; t is the loop time. Each icon's motion as PK asked
# (2026-12-11, second pass): see the line above each function. Check them with --icons before a full render.

def ic_range(spec, p, t):
    """The game's range icon as one shape, a diamond with a round hole (PK: the ring and four triangles of
    assets/base-range.svg read as separate pieces at this size). Selected, its four tips reach out and the sides follow."""
    a = spec["animation"]["range"]
    q = (p * a["pulses"]) % 1 if 0 < p < 1 else 0
    R = 11 + a["reach"] * math.sin(math.pi * q) ** 2                  # tip distance from the centre
    tips = [(12, 12 - R), (12 + R, 12), (12, 12 + R), (12 - R, 12)]
    d = [f"M{tips[0][0]:.3f} {tips[0][1]:.3f}"]
    for i in range(4):
        (x0, y0), (x1, y1) = tips[i], tips[(i + 1) % 4]
        mx, my = (x0 + x1) / 2, (y0 + y1) / 2
        nx, ny = mx - 12, my - 12
        n = math.hypot(nx, ny) or 1
        e = a["bulge"]                                               # sides a touch rounded, as the game's
        d.append(f"Q{mx + nx/n*e:.3f} {my + ny/n*e:.3f} {x1:.3f} {y1:.3f}")
    h = a["hole"]
    d.append(f"ZM12 {12 - h}a{h} {h} 0 1 0 0 {2*h}a{h} {h} 0 1 0 0 {-2*h}Z")
    return f'<path fill="#fff" fill-rule="evenodd" d="{"".join(d)}"/>'


def chest_angle(a, p):
    """The lid's opening angle in degrees: it swings open, holds, falls shut faster and faster, bounces once."""
    if not 0 < p < 1:
        return 0.0
    (o0, o1), (c0, c1), b = a["open"], a["close"], a["bounceLength"]
    if p < o0:
        return 0.0
    if p < o1:
        return a["angle"] * ease((p - o0) / (o1 - o0))
    if p < c0:
        return a["angle"]
    if p < c1:
        x = (p - c0) / (c1 - c0)
        return a["angle"] * (1 - x * x)
    if p < c1 + b:
        return a["bounce"] * math.sin(math.pi * (p - c1) / b)
    return 0.0


def ic_chest(spec, p, t):
    """A 3D chest seen from the front, its lid hinged at the back (PK). The icon's lid is a box: the bevel is its top
    face seen from above, the band its front face. Opening, the lid turns about its back edge: its front edge rises,
    its top face turns away and its underside comes into view; the opening shows the accent inside."""
    a = spec["animation"]["chest"]
    th = math.radians(chest_angle(a, p))
    if th == 0:                                                      # closed: the icon as drawn, in one piece
        return ('<g transform="translate(12 12) scale(.9604) translate(-12 -12)" fill="#fff">'
                '<path d="M2 12h8v2h4v-2h8v9H2v-9Z"/><path d="M5 3h14l3 5v2h-8V8h-4v2H2V8l3-5Z"/><path d="M11 9h2v4h-2z"/></g>')
    D, H, S, HV = 10.0, 2.0, 0.5, 5.0      # lid depth and height; depth drawn at half; the hinge's height in the icon
    def pt(x0, dy, dz):                    # a lid point, (dy, dz) from the hinge when closed, after the turn
        dy, dz = dy * math.cos(th) + dz * math.sin(th), dz * math.cos(th) - dy * math.sin(th)
        f = (7 + 0.3 * dz) / 10            # nearer is wider: the icon's bevel narrows 20 -> 14 toward the back
        return 12 + (x0 - 12) * f, HV - dy + S * dz
    def quad(x0, x1, c0, c1, **kw):        # c0, c1: (dy, dz) of the near and far edge
        pts = [pt(x0, *c0), pt(x1, *c0), pt(x1, *c1), pt(x0, *c1)]
        attrs = "".join(f' {k.replace("_", "-")}="{v}"' for k, v in kw.items())
        return f'<polygon points="{" ".join(f"{x:.3f},{y:.3f}" for x, y in pts)}"{attrs}/>'
    acc = spec["colors"]["accent"]
    glow = min(1.0, math.degrees(th) / 20)
    inside = (f'<polygon points="2,12 22,12 19,7 5,7" fill="{acc}" opacity="{glow:.3f}"/>' if th > 0 else "")
    lid = ""
    turned = -D * math.sin(th) + S * D * math.cos(th) < 0      # the front edge above the hinge: underside shows
    if turned:
        lid += quad(2, 22, (0, 0), (0, D), fill=acc, opacity=f'{a["underOpacity"]:.3f}')
    else:
        lid += quad(2, 22, (H, D), (H, 0), stroke="#fff", stroke_width=".1")   # top face; the stroke shuts the seam
    lid += (quad(2, 10, (0, D), (H, D), stroke="#fff", stroke_width=".1")
            + quad(14, 22, (0, D), (H, D), stroke="#fff", stroke_width=".1"))   # front face, around the latch
    lid += quad(11, 13, (-3, D), (1, D))                         # the latch hangs from it
    return (f'<g transform="translate(12 12) scale(.9604) translate(-12 -12)" fill="#fff">{inside}'
            f'<path d="M2 12h8v2h4v-2h8v9H2v-9Z"/>{lid}</g>')


def ic_palbox(spec, p, t):
    """The front grid slides back and becomes the rear page; a new grid slides in from the bottom, in front of it."""
    a = spec["animation"]["palbox"]
    q = ease((p - a["start"]) / a["length"]) if 0 < p < 1 else 0.0
    if q <= 0 or q >= 1:
        return ('<g fill="none" stroke="#fff" stroke-width="1.7" stroke-linejoin="round"><path d="M5 4h17v17H5z"/>'
                '<path d="M2 17V1h16"/><path d="M10.5 4v17M16.5 4v17M5 9.5h17M5 15.5h17"/></g>')
    k = a["shift"]
    back = ease(q / 0.5)                                             # first the old front moves back...
    land = ease((q - 0.3) / 0.6)                                     # ...while the new one slides in over it
    # The old front keeps its top and left edges (shifted back, exactly the resting icon's rear L); its right and
    # bottom edges and its lines fade out as the new grid covers them (PK, 2026-12-11).
    gone = ease((land - a["fadeFrom"]) / (1 - a["fadeFrom"]))     # late, once the new grid mostly covers them
    old_rest = f'<g opacity="{1 - gone:.3f}"><path d="M5 4h17v17H5z"/><path d="M10.5 4v17M16.5 4v17M5 9.5h17M5 15.5h17"/></g>'
    rear = (f'<path transform="translate({-k*back:.3f} {-k*back:.3f})" d="M2 17V1h16" opacity="{1 - back:.3f}"/>'
            f'<g transform="translate({-k*back:.3f} {-k*back:.3f})"><path d="M5 20V4h16"/>{old_rest}</g>')
    # The new grid slides up from below the tile's bottom edge, solid, and hides what it passes over (a mask, so the
    # tile keeps its colour); the tile's edge cuts it while it is still outside.
    cover = f'translate(0 {a["slide"]*(1 - land):.3f})'
    pad = spec["icons"]["padding"] * 24 / (spec["icons"]["size"] - 2 * spec["icons"]["padding"])
    mask = (f'<mask id="pbm" maskUnits="userSpaceOnUse" x="-12" y="-12" width="48" height="60"><rect x="-12" y="-12" width="48" height="60" fill="#fff"/>'
            f'<rect transform="{cover}" x="5" y="4" width="17" height="17" fill="#000"/></mask>'
            f'<clipPath id="pbcut"><rect x="-{pad:.2f}" y="-{pad:.2f}" width="{24 + 2*pad:.2f}" height="{24 + 2*pad:.2f}"/></clipPath>')
    new = (f'<g transform="{cover}"><path d="M5 4h17v17H5z"/>'
           '<path d="M10.5 4v17M16.5 4v17M5 9.5h17M5 15.5h17"/></g>') if land > 0 else ""
    return (f'<defs>{mask}</defs><g fill="none" stroke="#fff" stroke-width="1.7" stroke-linejoin="round" clip-path="url(#pbcut)">'
            f'<g mask="url(#pbm)">{rear}</g>{new}</g>')


# The flame of assets/torch-bonus.svg, its bottom arc as two cubic quarters so every point can move: pairs of
# (control, control, end) after the start point.
FLAME = [(12, 1.5), (15, 4.6), (17.2, 7.1), (17.2, 10), (17.2, 12.872), (14.872, 15.2), (12, 15.2),
         (9.128, 15.2), (6.8, 12.872), (6.8, 10), (6.8, 8.4), (7.5, 7), (8.6, 5.8),
         (8.8, 7.3), (9.5, 8.2), (10.5, 8.6), (9.9, 5.7), (10.3, 3.4), (12, 1.5)]


def ic_torch(spec, p, t):
    """The flame keeps its shape and bends like fire in a draft: the tip sways most, the base not at all; its height
    flickers and its body breathes a little; embers rise. Every point moves with the whole, nothing on its own."""
    a = spec["animation"]["torch"]
    on = 1.0 if 0 < p < 1 else 0.0
    dx = on * a["sway"] * (0.8 * math.sin(5.1 * t) + 0.3 * math.sin(8.3 * t + 1))
    sy = on * a["stretch"] * (0.6 * math.sin(7.7 * t + 0.5) + 0.4 * math.sin(12.9 * t))
    bw = on * a["breathe"] * math.sin(9.1 * t + 2)
    base = 15.2
    pts = []
    for x, y in FLAME:
        h = max(0.0, (base - y) / 13.7)
        pts.append((12 + (x - 12) * (1 + bw) + dx * h ** 1.6, base - (base - y) * (1 + sy)))
    d = f"M{pts[0][0]:.3f} {pts[0][1]:.3f}" + "".join(
        f"C{pts[i][0]:.3f} {pts[i][1]:.3f} {pts[i+1][0]:.3f} {pts[i+1][1]:.3f} {pts[i+2][0]:.3f} {pts[i+2][1]:.3f}"
        for i in range(1, len(pts), 3)) + "Z"
    embers = ""
    if on:
        for i in range(a["embers"]):
            g = (t * 1.3 + i / a["embers"]) % 1
            ex = 12 + dx + 2.6 * math.sin(i * 2.4 + g * 4)
            embers += f'<rect x="{ex - .45:.3f}" y="{1.2 - 6*g:.3f}" width=".9" height=".9" opacity="{math.sin(math.pi*g)*0.9:.3f}"/>'
    return (f'<g fill="#fff"><path d="{d}"/>{embers}'
            '<path d="M7.2 16.6h9.6l-1.3 5.4a1.6 1.6 0 0 1-1.6 1.2h-3.6a1.6 1.6 0 0 1-1.6-1.2l-1.5-5.4Z"/></g>')


PLUS = "M15 1h3v3h3v3h-3v3h-3V7h-3V4h3z"
# The wall of assets/structure-health.svg, brick by brick in building order: bottom row first, the + last.
BRICKS = ["M1 19h10v3H1z", "M12 19h11v3H12z", "M1 15h5v3H1z", "M7 15h10v3H7z", "M18 15h5v3h-5z",
          "M1 11h10v3H1z", "M12 11h11v3H12z", PLUS]


def ic_wall(spec, p, t):
    """A wall being built: the pieces fall into place one by one with a slight bounce, the + last."""
    a = spec["animation"]["wall"]
    if not 0 < p < 1:
        return f'<g fill="#fff"><path d="{"".join(BRICKS)}"/></g>'
    if p < a["start"]:                                               # the standing wall fades away before the build
        return f'<g fill="#fff" opacity="{1 - ease(p / a["start"]):.3f}"><path d="{"".join(BRICKS)}"/></g>'
    out = []
    for i, piece in enumerate(BRICKS):
        g = (p - a["start"] - i * a["each"]) / a["fall"]
        if g <= 0:
            continue
        if g < 0.65:
            off = -a["drop"] * (1 - (g / 0.65) ** 2)                    # falling, faster and faster
        elif g < 1:
            off = -a["bounce"] * math.sin(math.pi * (g - 0.65) / 0.35)  # one small bounce
        else:
            off = 0.0
        out.append(f'<path transform="translate(0 {off:.3f})" d="{piece}" opacity="{min(1, g * 5):.3f}"/>')
    pad = spec["icons"]["padding"] * 24 / (spec["icons"]["size"] - 2 * spec["icons"]["padding"])
    return (f'<defs><clipPath id="hpcut"><rect x="-{pad:.2f}" y="-{pad:.2f}" width="{24 + 2*pad:.2f}" height="{24 + 2*pad:.2f}"/></clipPath></defs>'
            f'<g fill="#fff" clip-path="url(#hpcut)">{"".join(out)}</g>')


CHEVRON = "M12 0 20.4 7.8 17.9 10.4 12 4.9 6.1 10.4 3.6 7.8Z"   # tip at y 0: the top one sits at +1.6, the lower at +8.6


def ic_exp(spec, p, t):
    """The top chevron fades out upward, the lower one moves up, a new one rises from behind the floor line."""
    a = spec["animation"]["exp"]
    q = ease((p - a["start"]) / a["length"]) if 0 < p < 1 else 0.0
    top = f'<path transform="translate(0 {1.6 - 6*q:.3f})" d="{CHEVRON}" opacity="{1 - q:.3f}"/>'
    low = f'<path transform="translate(0 {8.6 - 7*q:.3f})" d="{CHEVRON}"/>'
    new = ""
    if q > 0:                                                        # starts fully under the line; the line cuts it
        new = (f'<defs><clipPath id="expcut"><rect x="-6" y="-12" width="36" height="{12 + a["cut"]:.2f}"/></clipPath></defs>'
               f'<g clip-path="url(#expcut)"><path transform="translate(0 {a["cut"] + 0.4 - (a["cut"] + 0.4 - 8.6)*q:.3f})" d="{CHEVRON}"/></g>')
    return f'<g fill="#fff">{top}{low}{new}<path d="M3 20.6h18v2.2H3z"/></g>'


# The tiles of the features after the six bonuses (PK, 2026-12-13: "i like how palished has all the feature lay out like
# that, id like something similar with GG's"): one tile per feature, white like the others, each with its own motion.
TILE = "#061a1e"                                                     # the tile's own colour, for cut-outs


def tile_clip(spec, name):
    pad = spec["icons"]["padding"] * 24 / (spec["icons"]["size"] - 2 * spec["icons"]["padding"])
    return (f'<defs><clipPath id="{name}"><rect x="-{pad:.2f}" y="-{pad:.2f}" width="{24 + 2*pad:.2f}" '
            f'height="{24 + 2*pad:.2f}"/></clipPath></defs>')


def ic_stand(spec, p, t):
    """The break-group cup of the Monitoring Stand's work list (assets/stand-group.svg), white; selected, its steam rises
    and fades, twice."""
    q = (p * 2) % 1 if 0 < p < 1 else 0.0
    steam = ""
    for x in (8.3, 11.8):
        rise, op = (-3.2 * q, 1 - q) if q else (0.0, 1.0)
        new = (f'<path transform="translate(0 {3.2 - 3.2*q:.3f})" d="M{x + 0.1:.1f} 9C{x - 1.1:.1f} 8.2 {x - 1.1:.1f} 7.4 {x - 0.1:.1f} 6.7'
               f'C{x + 0.8:.1f} 6 {x + 0.8:.1f} 5.4 {x:.1f} 5" opacity="{q:.3f}"/>') if q else ""
        steam += (f'<path transform="translate(0 {rise:.3f})" d="M{x + 0.1:.1f} 9C{x - 1.1:.1f} 8.2 {x - 1.1:.1f} 7.4 {x - 0.1:.1f} 6.7'
                  f'C{x + 0.8:.1f} 6 {x + 0.8:.1f} 5.4 {x:.1f} 5" opacity="{op:.3f}"/>' + new)
    return (tile_clip(spec, "standcut") + '<g clip-path="url(#standcut)">'
            f'<g fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round" transform="translate(0 1)">{steam}</g>'
            '<g transform="translate(0 1)"><path fill="#fff" fill-rule="evenodd" d="M13.6 11.8H15.8A3 3 0 0 1 18.8 14.8V15.2A3 3 0 0 1 15.8 18.2H13.6Z'
            'M14.6 13.8H15.6A1.2 1.2 0 0 1 16.8 15V15A1.2 1.2 0 0 1 15.6 16.2H14.6Z"/>'
            '<path fill="#fff" d="M5.2 11.6A4.7 1.4 0 0 1 14.6 11.6V17A2.8 2.8 0 0 1 11.8 19.8H8A2.8 2.8 0 0 1 5.2 17Z"/>'
            f'<ellipse cx="9.9" cy="11.8" rx="3.8" ry="1" fill="{TILE}"/></g></g>')


SWATCHES = ["#FF2A1A", "#FFE81A", "#4AB8FF", "#9A4AFF"]              # Red, Yellow, Sky, Violet of src/colors.lua


def ic_colors(spec, p, t):
    """A painter's palette: an oval with a notch on its right and a thumb hole kept apart from it (PK, 13 Dec.: the
    hole run into the notch read as a bitten cookie), four dabs along the top (four swatches in a grid read as another
    brand's logo); selected, its dabs take base colours one after the other, then go dark again."""
    dabs = ((5.6, 13.4), (6.9, 8.6), (11.2, 5.9), (16.2, 6.4))
    holes = "".join(f'<circle cx="{x}" cy="{y}" r="2.0" fill="#000"/>' for x, y in dabs)
    # Notch, thumb hole and dabs are cut out (a mask), not painted in the tile's colour: the tiles are see-through,
    # and a painted notch showed as a dark disc past the palette's edge.
    out = ['<mask id="palette-cut" maskUnits="userSpaceOnUse" x="-2" y="-2" width="28" height="28">'
           '<rect x="-2" y="-2" width="28" height="28" fill="#fff"/>'
           f'<circle cx="21.4" cy="15.6" r="3.3" fill="#000"/><circle cx="15.0" cy="16.2" r="1.75" fill="#000"/>{holes}</mask>'
           '<g mask="url(#palette-cut)"><ellipse cx="11.6" cy="12.2" rx="10.9" ry="9.2" transform="rotate(-14 11.6 12.2)" fill="#fff"/></g>']
    for i, (x, y) in enumerate(dabs):
        on = ease((p - 0.08 - 0.12 * i) / 0.1) * (1 - ease((p - 0.82) / 0.12)) if 0 < p < 1 else 0.0
        if on > 0:
            out.append(f'<circle cx="{x}" cy="{y}" r="{2.0 + 0.5*on:.2f}" fill="{SWATCHES[i]}" opacity="{on:.3f}"/>')
    return "".join(out)


def ic_dock(spec, p, t):
    """A Pal sphere; selected, it drops into place from above with a small bounce, and a ring bursts out (the dock)."""
    if 0 < p < 1:
        g = (p - 0.08) / 0.32
        if g <= 0:
            y, op = 0.0, 1 - ease(p / 0.08)                          # the old one leaves first
        elif g < 0.75:
            y, op = -26 * (1 - (g / 0.75) ** 2), 1.0                 # falling, faster and faster
        elif g < 1:
            y, op = -1.6 * math.sin(math.pi * (g - 0.75) / 0.25), 1.0
        else:
            y, op = 0.0, 1.0
        b = (p - 0.42) / 0.3                                         # the burst, once it has landed
        burst = (f'<circle cx="12" cy="12" r="{10 + 5*ease(b):.2f}" fill="none" stroke="#fff" stroke-width="1.4" '
                 f'opacity="{0.9*(1 - ease(b)):.3f}"/>') if 0 < b < 1 else ""
    else:
        y, op, burst = 0.0, 1.0, ""
    ball = (f'<g transform="translate(0 {y:.3f})" opacity="{op:.3f}"><circle cx="12" cy="12" r="10" fill="#fff"/>'
            f'<rect x="1" y="11" width="22" height="2" fill="{TILE}"/><circle cx="12" cy="12" r="4" fill="{TILE}"/>'
            '<circle cx="12" cy="12" r="2.4" fill="#fff"/></g>')
    return tile_clip(spec, "dockcut") + f'<g clip-path="url(#dockcut)">{burst}{ball}</g>'


def ic_glyph(spec, p, t):
    """The base glyph: a diamond frame with the free camp's castle inside; selected, it makes one slow turn, as a glyph
    does when it does not face you."""
    turn = math.cos(2 * math.pi * ease(p)) if 0 < p < 1 else 1.0
    art = ('<path fill="#fff" fill-rule="evenodd" d="M12 .5 23.5 12 12 23.5 .5 12Z M12 3.6 3.6 12 12 20.4 20.4 12Z"/>'
           '<path fill="#fff" d="M8.4 10.2h7.2v6.6H8.4z M8.4 8.6h1.6v1.8H8.4z M11.2 8.6h1.6v1.8h-1.6z M14 8.6h1.6v1.8H14z"/>'
           f'<path fill="{TILE}" d="M11 16.8v-2.3a1 1 0 0 1 2 0v2.3z"/>')
    return f'<g transform="translate(12 12) scale({turn:.4f} 1) translate(-12 -12)">{art}</g>'


def ic_wave(spec, p, t):
    """The upgrade wave: rings leave the Palbox over the ground; selected, they move out, the outer one fading, a new
    one coming from the Palbox, twice."""
    q = (p * 2) % 1 if 0 < p < 1 else 0.0
    arcs = []
    for k in range(4):
        r = 0.4 + 3.6 * (k + q)
        op = q if k == 0 else (1 - q if k == 3 else 1.0)
        if r < 1 or op <= 0.01:
            continue
        arcs.append(f'<path d="M{12 - r:.3f} 19.6A{r:.3f} {r:.3f} 0 0 1 {12 + r:.3f} 19.6" opacity="{op:.3f}"/>')
    return (tile_clip(spec, "wavecut") + '<g clip-path="url(#wavecut)">'
            f'<g fill="none" stroke="#fff" stroke-width="2">{"".join(arcs)}</g>'
            '<path fill="#fff" d="M1 19.6h22v1.8H1z M10.6 16h2.8v3.6h-2.8z"/></g>')


DRAW = {"base-range": ic_range, "chest-bonus": ic_chest, "palbox-bonus": ic_palbox, "torch-bonus": ic_torch,
        "structure-health": ic_wall, "pal-exp-bonus": ic_exp, "monitoring-stand": ic_stand, "base-colors": ic_colors,
        "dock-sphere": ic_dock, "base-glyph": ic_glyph, "upgrade-wave": ic_wave}


def icon_sheet(spec, steps=10):
    """Every icon at `steps` moments of its selection, large, side by side: the place to judge each motion."""
    fps, step = spec["animation"]["fps"], spec["animation"]["secondsPerIcon"]
    ic = spec["icons"]
    art = 120                                                        # the icon's 24 units, in sheet pixels
    tile = art * ic["size"] / (ic["size"] - 2 * ic["padding"])       # the tile around it, in the banner's proportions
    cell, pad, n = round(tile + 30), 24, len(ic["list"])
    W, H = steps * cell + pad * 2, n * cell + pad * 2
    o = [f'<svg xmlns="{SVG}" width="{W}" height="{H}"><rect width="{W}" height="{H}" fill="#203036"/>']
    for r, item in enumerate(spec["icons"]["list"]):
        for c in range(steps):
            p = (c + 0.5) / steps
            t = (r + p) * step
            x, y = pad + c * cell, pad + r * cell
            tx, ty = x + (cell - tile) / 2, y + 6
            o.append(f'<rect x="{tx:.1f}" y="{ty:.1f}" width="{tile:.1f}" height="{tile:.1f}" fill="{spec["colors"]["tile"]}" '
                     f'stroke="{spec["colors"]["outline"]}" stroke-width="2"/>'
                     f'<g transform="translate({tx + (tile - art)/2:.1f} {ty + (tile - art)/2:.1f}) scale({art/24:.4f})">'
                     f'{DRAW[item["id"]](spec, p, t).replace("pbm", f"pbm{r}{c}").replace("expcut", f"expcut{r}{c}").replace("hpcut", f"hpcut{r}{c}").replace("pbcut", f"pbcut{r}{c}")}</g>'
                     f'<text x="{x+cell/2}" y="{y+cell-4}" text-anchor="middle" font-family="Fira Sans" font-size="14" fill="#9af5de">p {p:.2f}</text>')
    o.append("</svg>")
    return render("\n".join(o), ROOT / spec["outputs"]["iconSheet"], keep_svg=False)


# ---------------------------------------------------------------------------- one picture

def loop_length(spec):
    return spec["animation"]["secondsPerIcon"] * len(spec["icons"]["list"])


def picture(spec, t=None, line=True):
    """The banner at time t of the loop (None: the still, no selection, no drift, no shine)."""
    c, L, ic, sel, sh = spec["colors"], layout(spec, line), spec["icons"], spec["selection"], spec["shine"]
    W, H = L["W"], L["H"]
    step = spec["animation"]["secondsPerIcon"]
    if t is None:
        pan, k, u, shine = 0.0, -1, 0.0, None
    else:
        # A panorama (PK, 2026-12-11): centre, left, right, centre over one loop, turning smoothly at each end.
        pan = math.sin(2 * math.pi * t / loop_length(spec))            # +1: the picture's left edge on screen
        k, u = int(t // step), (t % step) / step
        shine = -2 * sh["width"] + (L["group"] + 4 * sh["width"]) * ease(t / sh["duration"]) if t < sh["duration"] else None

    def weight(j):
        if j != k:
            return 0.0
        return ease(u / sel["fade"]) if u < 0.5 else ease((1 - u) / sel["fade"])

    o = [f'<svg xmlns="{SVG}" width="{W}" height="{H}" viewBox="0 0 {W} {H}">',
         "<title>Growing Grounds — banner (tools/banner/banner.json)</title><defs>",
         f'<radialGradient id="shade" cx="50%" cy="48%" r="70%"><stop offset="0" stop-color="{c["shade"]}" stop-opacity="{spec["backdrop"]["shadeCenter"]}"/>'
         f'<stop offset="1" stop-color="{c["shade"]}" stop-opacity="{spec["backdrop"]["shadeEdge"]}"/></radialGradient>',
         '<filter id="lift" x="-30%" y="-30%" width="160%" height="170%"><feGaussianBlur in="SourceAlpha" stdDeviation="9"/><feOffset dy="8"/>'
         '<feComponentTransfer><feFuncA type="linear" slope="0.55"/></feComponentTransfer><feMerge><feMergeNode/><feMergeNode in="SourceGraphic"/></feMerge></filter>',
         f'<filter id="glow" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="{sel["glowBlur"]}"/></filter>']
    if shine is not None:
        sx = L["x0"] + shine
        o.append(f'<linearGradient id="band" gradientUnits="userSpaceOnUse" x1="{sx - sh["width"]*0.8:.1f}" y1="{L["top"]}" x2="{sx + sh["width"]*0.2:.1f}" y2="{L["top"] + L["wh"]}">'
                 f'<stop offset="0" stop-color="#fff" stop-opacity="0"/><stop offset="0.5" stop-color="#fff" stop-opacity="{sh["opacity"]}"/>'
                 '<stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>'
                 f'<mask id="ink"><g transform="{L["markT"]}">{white(spec["_mark"])}</g><g transform="{L["wordT"]}">{white(spec["_word"])}</g></mask>')
    o.append("</defs>")
    z = spec["backdrop"]["panZoom"]                                   # drawn larger, so there is room to pan
    room = W * (z - 1) / 2
    o.append(f'<image x="{W/2 - W*z/2 + room*pan:.2f}" y="{H/2 - H*z/2:.2f}" width="{W*z:.2f}" height="{H*z:.2f}" href="{spec["_backdrop"]}"/>')
    o.append(f'<rect width="{W}" height="{H}" fill="url(#shade)"/>')
    o.append(f'<g transform="{L["markT"]}">{spec["_mark"]}</g><g transform="{L["wordT"]}">{spec["_word"]}</g>')
    if shine is not None:
        o.append(f'<rect width="{W}" height="{H}" fill="url(#band)" mask="url(#ink)"/>')
    s = spec["subtitle"]
    spans = "".join(f'<tspan fill="{c[col]}">{html.escape(txt)}</tspan>' for txt, col in s["parts"])
    o.append(f'<text x="{W/2}" y="{L["subY"]:.1f}" text-anchor="middle" textLength="{L["subW"]}" lengthAdjust="spacingAndGlyphs" '
             f'font-family="Fira Sans" font-size="{s["size"]}" font-weight="500" font-style="italic" xml:space="preserve">{spans}</text>')
    size, pad = ic["size"], ic["padding"]
    for j, item in enumerate(ic["list"]):
        w_ = weight(j)
        x = L["iconX"] + j * (size + ic["gap"])
        cx, cy = x + size / 2, L["iconY"] + size / 2
        op = 1.0 if t is None else sel["dimIdle"] + (1 - sel["dimIdle"]) * w_
        o.append(f'<g transform="translate({cx} {cy}) scale({1 + sel["grow"]*w_:.4f}) translate({-cx} {-cy})" opacity="{op:.3f}">')
        if w_ > 0.01:
            o.append(f'<rect x="{x}" y="{L["iconY"]}" width="{size}" height="{size}" rx="{ic["radius"]}" fill="{c["accent"]}" '
                     f'opacity="{sel["glow"]*w_:.3f}" filter="url(#glow)"/>')
        ow = sel["outlineWidth"][0] + (sel["outlineWidth"][1] - sel["outlineWidth"][0]) * w_
        o.append(f'<g filter="url(#lift)"><rect x="{x}" y="{L["iconY"]}" width="{size}" height="{size}" rx="{ic["radius"]}" '
                 f'fill="{c["tile"]}" fill-opacity="{c["tileOpacity"]}" stroke="{c["outline"]}" '
                 f'stroke-opacity="{c["outlineOpacity"] + (1 - c["outlineOpacity"])*w_:.3f}" stroke-width="{ow:.2f}"/>'
                 f'<g transform="translate({x + pad} {L["iconY"] + pad}) scale({(size - 2*pad)/24:.4f})">'
                 f'{DRAW[item["id"]](spec, u if j == k else 0, t or 0)}</g></g></g>')
    if t is not None and spec["animation"]["exp"]["xp"] and ic["list"][k]["id"] == "pal-exp-bonus" \
            and spec["animation"]["exp"]["xpFrom"] < u < 0.97:
        a = spec["animation"]["exp"]                                # +XP rises inside the EXP tile, above the chevrons
        g = (u - a["xpFrom"]) / (0.97 - a["xpFrom"])               # after the old chevron is gone
        sc = 1 + sel["grow"] * weight(k)
        cx = L["iconX"] + k * (size + ic["gap"]) + size / 2
        top = L["iconY"] + size / 2 - size * sc / 2
        o.append(f'<text x="{cx:.1f}" y="{top + (pad + 10 - 8*g)*sc:.1f}" text-anchor="middle" font-family="Fira Sans" '
                 f'font-size="{a["xpSize"]*sc:.1f}" font-weight="800" fill="{c["accent"]}" opacity="{math.sin(math.pi*min(1, g*1.2)):.3f}">{html.escape(a["xp"])}</text>')
    if line and t is not None:
        ln, a = spec["line"], weight(k)
        o.append(f'<text x="{W/2}" y="{L["lineY"] + ln["rise"]*(1 - a):.1f}" text-anchor="middle" font-family="Fira Sans" font-size="{ln["size"]}" '
                 f'font-weight="{ln["weight"]}" fill="{c["accent"]}" opacity="{a:.3f}">{label(spec, ic["list"][k])}</text>')
    o.append(spec["_corners"])
    o.append("</svg>")
    return "\n".join(o) + "\n"


def label(spec, item):
    """The line under the icons, as SVG text runs: the bonus's title in the accent, then the spec's suffix in its own
    colour (PK: "Chest slots Bonus", Bonus in white), then the value if the spec turns values on."""
    ln, c = spec["line"], spec["colors"]
    out = html.escape(item["title"])
    suffix = item["suffix"] if "suffix" in item else ln.get("suffix")   # an item may drop it: "Base glyphs", no "Bonus"
    if suffix:
        out += f' <tspan fill="{c[suffix["color"]]}">{html.escape(suffix["text"])}</tspan>'
    if ln.get("showValue") and item.get("value"):
        out += " " + html.escape(item["value"])
    return out


def render(svg, png, keep_svg=True):
    png.parent.mkdir(parents=True, exist_ok=True)
    src = png.with_suffix(".svg")
    src.write_text(svg)
    subprocess.run(["rsvg-convert", "-o", str(png), str(src)], check=True)
    if not keep_svg:
        src.unlink()   # each frame's SVG carries the 3 MB backdrop
    return png


# ---------------------------------------------------------------------------- outputs

def frames(spec, which=None):
    fps = spec["animation"]["fps"]
    n = round(loop_length(spec) * fps)
    out = ROOT / spec["outputs"]["frames"]
    which = list(range(n)) if which is None else which
    with ThreadPoolExecutor(3) as pool:
        list(pool.map(lambda i: render(picture(spec, i / fps), out / f"{i:03d}.png", keep_svg=False), which))
    return n, out


def encode(spec, out):
    fps, o = spec["animation"]["fps"], spec["outputs"]
    webp, gif = ROOT / o["webp"]["file"], ROOT / o["gif"]["file"]
    webp.parent.mkdir(parents=True, exist_ok=True)
    # Every frame a key frame (kmax 1). ffmpeg's libwebp_anim keeps none: each frame is drawn over the last, and the
    # encoder leaves 8 px squares that barely changed as they were, so the panning backdrop broke into blocks (PK,
    # 13 Dec., on Nexus). Key frames every 6 frames still showed steps on the cliff before each key frame.
    w = o["webp"]["width"]
    names = sorted(out.glob("*.png"))
    pics = [Image.open(p).convert("RGB") for p in names]
    pics = [im.resize((w, round(im.height * w / im.width / 2) * 2), Image.LANCZOS) for im in pics]
    pics[0].save(webp, save_all=True, append_images=pics[1:], duration=round(1000 / fps), loop=0,
                 quality=o["webp"]["quality"], method=4, kmin=0, kmax=1, allow_mixed=False, minimize_size=False)
    del pics
    # The GIF (CurseForge) is lighter than the WebP: an ordered dither and its own rate. 960 px, 15 fps and an
    # error-diffusion dither weighed 18.4 MB; 800 px, 12 fps and bayer 8.4 MB, the words and icons as clean.
    g = o["gif"]
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-threads", "3", "-framerate", str(fps), "-i", str(out / "%03d.png"),
                    "-vf", f"fps={g.get('fps', fps)},scale={g['width']}:-2:flags=lanczos,split[a][b];"
                    f"[a]palettegen=max_colors={g['colors']}:stats_mode=diff[p];"
                    "[b][p]paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle", "-loop", "0", str(gif)], check=True)
    return webp, gif


def preview(spec, n, out, files):
    """A page to look at any moment: plays the frames, a slider picks one, the spec is shown beside."""
    page = ROOT / spec["outputs"]["preview"]
    rel = lambda p: Path(*[".."] * (len(page.parent.relative_to(ROOT).parts))) / p.relative_to(ROOT)
    names = json.dumps([str(rel(out / f"{i:03d}.png")) for i in range(n)])
    shown = {k: v for k, v in spec.items() if not k.startswith("_")}
    sizes = " · ".join(f'{p.name} {p.stat().st_size/1e6:.2f} MB' for p in files if p.exists())
    page.write_text(f"""<!DOCTYPE html><html><head><meta charset="utf-8"><title>Growing Grounds banner — preview</title>
<style>body{{background:#111;color:#ddd;font:14px Fira Sans,sans-serif;margin:16px;display:grid;grid-template-columns:1fr 420px;gap:16px}}
img{{width:100%;display:block;border:1px solid #333}}pre{{background:#1b1b1f;padding:10px;overflow:auto;max-height:90vh;font-size:12px}}
.bar{{display:flex;gap:10px;align-items:center;margin:8px 0}}input[type=range]{{flex:1}}button{{background:#1ee8c2;border:0;padding:6px 12px;font-weight:600}}
.card{{width:470px;height:262px;overflow:hidden;border:1px solid #333;margin-top:8px}}.card img{{width:470px;height:262px;object-fit:cover;border:0}}</style></head>
<body><div><img id="f"><div class="bar"><button id="play">Pause</button><input id="s" type="range" min="0" max="{n-1}" value="0"><span id="n"></span></div>
<div>Nexus card size (235 × 131, shown at 2×):</div><div class="card"><img id="c"></div>
<p>Edit <b>tools/banner/banner.json</b>, run <b>python3 tools/banner/render_banner.py</b>, reload this page. Outputs: {html.escape(sizes)}</p></div>
<pre>{html.escape(json.dumps(shown, indent=2))}</pre>
<script>const F={names},fps={spec['animation']['fps']};let i=0,run=true;const f=document.getElementById('f'),c=document.getElementById('c'),s=document.getElementById('s'),n=document.getElementById('n');
F.forEach(u=>{{const im=new Image();im.src=u}});
function show(){{f.src=F[i];c.src=F[i];s.value=i;n.textContent='frame '+i+' · '+(i/fps).toFixed(2)+' s'}}
s.oninput=()=>{{i=+s.value;show()}};document.getElementById('play').onclick=e=>{{run=!run;e.target.textContent=run?'Pause':'Play'}};
setInterval(()=>{{if(run){{i=(i+1)%F.length;show()}}}},1000/fps);show();</script></body></html>
""")
    return page


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--still", action="store_true", help="render the still banner only")
    ap.add_argument("--frames", nargs="+", type=int, help="render only these animation frames")
    ap.add_argument("--icons", action="store_true", help="render the icon review sheet only (each icon through its selection)")
    ap.add_argument("--spec", default=str(SPEC_PATH), help="another spec, e.g. tools/banner/banner-glance.json (a draft)")
    args = ap.parse_args()
    spec = load(args.spec)
    if args.icons:
        print(icon_sheet(spec).relative_to(ROOT)); return
    still = render(picture(spec, None, line=spec["outputs"]["still"]["line"]), ROOT / spec["outputs"]["still"]["file"])
    if args.still:
        print(still.relative_to(ROOT)); return
    if args.frames:
        n, out = frames(spec, args.frames)
        print(f"{len(args.frames)} of {n} frames in {out.relative_to(ROOT)}"); return
    n, out = frames(spec)
    files = encode(spec, out)
    page = preview(spec, n, out, [still, *files])
    for p in (still, *files, page):
        print(f"{p.relative_to(ROOT)}  {p.stat().st_size/1e6:.2f} MB")


if __name__ == "__main__":
    main()
