"""Render the Growing Grounds banner from tools/banner/banner.json, the one place where its values live.

PK, 2026-12-11: "make it like a website or a script which you can render and change anything, do not generate it on
the go". So: every text, colour, size, timing and animation amount is read from the spec; this file only draws. The
same spec gives the still banner, every animation frame, the GIF, the animated WebP and a preview page with a frame
slider and the spec beside it.

Layout (PK, 2026-12-11): the GG mark beside the title, both centred; the subtitle under them over two thirds of
their width, "ultimate" in the accent; a row of the mod's white reward icons; under it, in the accent, the bonus of
the selected icon. Animation: the backdrop (PK's clearing) drifts, a shine crosses the mark and title, the icons are
selected one by one and each one moves while selected (range stretches out, the chest opens, the Palbox brings new
slots and moves the prior ones back, the torch's fire moves, the structure's + heals, the EXP chevron leaves at the
top while a new one comes from the bottom with +XP).

Usage, from the mod folder:
  python3 tools/banner/render_banner.py                 everything: still, frames, GIF, WebP, preview
  python3 tools/banner/render_banner.py --still          the still only
  python3 tools/banner/render_banner.py --frames 12 40   only these frames (to check a moment)
Needs rsvg-convert, magick and ffmpeg, as the other showcase tools. Runs on 3 cores at most (PK at the machine).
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

ROOT = Path(__file__).resolve().parents[2]
SPEC_PATH = ROOT / "tools/banner/banner.json"
TEMPLATE = ROOT / "assets/showcase/source/legacy-20261110/banner-1920.svg"
SVG = "http://www.w3.org/2000/svg"


# ---------------------------------------------------------------------------- spec and fixed pieces

def load():
    spec = json.loads(SPEC_PATH.read_text())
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
    """The shape itself stretches out in all four directions, as one piece."""
    a = spec["animation"]["range"]
    q = (p * a["pulses"]) % 1 if 0 < p < 1 else 0
    s = math.sin(math.pi * q) ** 2                                   # out and back, smooth at both ends
    return (f'<g fill="#fff" transform="translate(12 12) scale({1 + a["stretch"]*s:.4f}) translate(-12 -12)">'
            '<path fill-rule="evenodd" d="M12 4.5a7.5 7.5 0 1 1 0 15a7.5 7.5 0 1 1 0-15ZM12 6.75a5.25 5.25 0 1 0 0 10.5a5.25 5.25 0 1 0 0-10.5Z"/>'
            '<path d="M12 1 15.75 5.5H8.25ZM23 12 18.5 15.75V8.25ZM12 23 8.25 18.5H15.75ZM1 12 5.5 8.25V15.75Z"/></g>')


def ic_chest(spec, p, t):
    """The lid lifts straight up with the middle latch; the accent shows inside."""
    a = spec["animation"]["chest"]
    o = (ease(p / a["open"]) if p < 0.5 else ease((1 - p) / a["open"])) if 0 < p < 1 else 0.0
    d = a["lift"] * o
    inside = (f'<rect x="2.4" y="{10 - d:.3f}" width="19.2" height="{2 + d:.3f}" fill="{spec["colors"]["accent"]}" opacity="{o:.3f}"/>'
              if o > 0.01 else "")
    return (f'<g transform="translate(12 12) scale(.9604) translate(-12 -12)" fill="#fff">{inside}'
            '<path d="M2 12h8v2h4v-2h8v9H2v-9Z"/>'
            f'<g transform="translate(0 {-d:.3f})"><path d="M5 3h14l3 5v2h-8V8h-4v2H2V8l3-5Z"/><path d="M11 9h2v4h-2z"/></g></g>')


def ic_palbox(spec, p, t):
    """The front grid slides back and becomes the rear page; a new grid lands on top of it, in front."""
    a = spec["animation"]["palbox"]
    q = ease((p - a["start"]) / a["length"]) if 0 < p < 1 else 0.0
    if q <= 0 or q >= 1:
        return ('<g fill="none" stroke="#fff" stroke-width="1.7" stroke-linejoin="round"><path d="M5 4h17v17H5z"/>'
                '<path d="M2 17V1h16"/><path d="M10.5 4v17M16.5 4v17M5 9.5h17M5 15.5h17"/></g>')
    k = a["shift"]
    back = ease(q / 0.5)                                             # first the old front moves back...
    land = ease((q - 0.3) / 0.6)                                     # ...while the new one drops onto it from above
    # Kept while the new grid covers them, then gone: the rear page of the resting icon is a bare L.
    old_lines = f'<path opacity="{1 - land:.3f}" d="M10.5 4v17M16.5 4v17M5 9.5h17M5 15.5h17"/>'
    rear = (f'<path transform="translate({-k*back:.3f} {-k*back:.3f})" d="M2 17V1h16" opacity="{1 - back:.3f}"/>'
            f'<g transform="translate({-k*back:.3f} {-k*back:.3f})"><path d="M5 4h17v17H5z"/>{old_lines}</g>')
    # What the new grid covers is hidden under it, in step with its arrival: a mask, so the tile keeps its colour.
    cover = f'translate(0 {-a["drop"]*(1 - land):.3f})'
    mask = (f'<mask id="pbm" maskUnits="userSpaceOnUse" x="-6" y="-12" width="36" height="42"><rect x="-6" y="-12" width="36" height="42" fill="#fff"/>'
            f'<rect transform="{cover}" x="5" y="4" width="17" height="17" fill="#000" opacity="{land:.3f}"/></mask>')
    new = (f'<g transform="{cover}" opacity="{land:.3f}"><path d="M5 4h17v17H5z"/>'
           '<path d="M10.5 4v17M16.5 4v17M5 9.5h17M5 15.5h17"/></g>') if land > 0 else ""
    return (f'<defs>{mask}</defs><g fill="none" stroke="#fff" stroke-width="1.7" stroke-linejoin="round">'
            f'<g mask="url(#pbm)">{rear}</g>{new}</g>')


def flame(tx, ty, lx, ly, ny, r):
    """The torch flame of assets/torch-bonus.svg with its tip (tx, ty), left tongue (lx, ly), notch depth ny and body r."""
    return (f'M{tx:.3f} {ty:.3f}C{tx + 3:.3f} {ty + 3.1:.3f} {12 + r:.3f} 7.1 {12 + r:.3f} 10'
            f'A{r:.3f} {r:.3f} 0 0 1 {12 - r:.3f} 10'
            f'C{12 - r:.3f} 8.4 {lx - 1.1:.3f} {ly + 1.2:.3f} {lx:.3f} {ly:.3f}'
            f'C{lx + .2:.3f} {ly + 1.5:.3f} {lx + .9:.3f} {ly + 2.4:.3f} 10.5 {ny:.3f}'
            f'C9.9 {ny - 2.9:.3f} {tx - 1.7:.3f} {ty + 1.9:.3f} {tx:.3f} {ty:.3f}Z')


def ic_torch(spec, p, t):
    """A burning flame: the tip sways and stretches, the left tongue licks on its own, the body breathes, embers rise."""
    a = spec["animation"]["torch"]
    on = 1.0 if 0 < p < 1 else 0.0
    w = lambda f, ph=0: math.sin(t * f + ph) * on
    tx = 12 + a["sway"] * (0.7 * w(7.3) + 0.3 * w(17.9, 1))
    ty = 1.5 + a["stretch"] * (0.6 * w(11.1, 2) + 0.4 * w(23.7))
    lx = 8.6 + a["lick"] * 0.5 * w(9.7, 3)
    ly = 5.8 + a["lick"] * (0.7 * w(13.3, 1) + 0.3 * w(29.1))
    ny = 8.6 + 0.6 * w(15.1, 2)
    r = 5.2 * (1 + a["breathe"] * w(19.3))
    embers = ""
    if on:
        for i in range(a["embers"]):
            g = (t * 1.6 + i / a["embers"]) % 1
            ex = 12 + 3.2 * math.sin(i * 2.4 + g * 5)
            embers += f'<rect x="{ex - .45:.3f}" y="{1.5 - 6*g:.3f}" width=".9" height=".9" opacity="{math.sin(math.pi*g):.3f}"/>'
    return (f'<g fill="#fff"><path d="{flame(tx, ty, lx, ly, ny, r)}"/>{embers}'
            '<path d="M7.2 16.6h9.6l-1.3 5.4a1.6 1.6 0 0 1-1.6 1.2h-3.6a1.6 1.6 0 0 1-1.6-1.2l-1.5-5.4Z"/></g>')


PLUS = "M15 1h3v3h3v3h-3v3h-3V7h-3V4h3z"


def ic_structure(spec, p, t):
    """The + turns to the accent, two + rise from it and fade, then it is white again in its place."""
    a = spec["animation"]["structure"]
    acc = spec["colors"]["accent"]
    if 0 < p < 1:                                                    # to the accent, held, back to white at the end
        c = ease(p / a["turn"]) if p < a["back"] else 1 - ease((p - a["back"]) / (0.97 - a["back"]))
    else:
        c = 0.0
    main = f'<path d="{PLUS}" fill="#fff"/><path d="{PLUS}" fill="{acc}" opacity="{c:.3f}"/>'
    rising = ""
    if 0 < p < 1:
        span = (a["back"] - a["turn"]) / a["copies"]
        for i in range(a["copies"]):
            g = (p - a["turn"] - i * span) / span                    # one after the other
            if 0 < g < 1:
                rising += (f'<path transform="translate(0 {-a["rise"]*ease(g):.3f})" d="{PLUS}" fill="{acc}" '
                           f'opacity="{(1 - g) ** 1.5 * min(1, g * 6):.3f}"/>')
        # Cut at the tile's inner edge (the icon box has its padding around it), so nothing floats past the tile.
        pad = spec["icons"]["padding"] * 24 / (spec["icons"]["size"] - 2 * spec["icons"]["padding"])
        rising = (f'<defs><clipPath id="hpcut"><rect x="-{pad:.2f}" y="-{pad:.2f}" width="{24 + 2*pad:.2f}" height="{24 + 2*pad:.2f}"/></clipPath></defs>'
                  f'<g clip-path="url(#hpcut)">{rising}</g>')
    wall = '<path fill="#fff" d="M1 11h10v3H1zM12 11h11v3H12zM1 15h5v3H1zM7 15h10v3H7zM18 15h5v3h-5zM1 19h10v3H1zM12 19h11v3H12z"/>'
    return f'<g>{wall}{rising}{main}</g>'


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


DRAW = {"base-range": ic_range, "chest-bonus": ic_chest, "palbox-bonus": ic_palbox, "torch-bonus": ic_torch,
        "structure-health": ic_structure, "pal-exp-bonus": ic_exp}


def icon_sheet(spec, steps=10):
    """Every icon at `steps` moments of its selection, large, side by side: the place to judge each motion."""
    fps, step = spec["animation"]["fps"], spec["animation"]["secondsPerIcon"]
    cell, pad, n = 200, 24, len(spec["icons"]["list"])
    W, H = steps * cell + pad * 2, n * cell + pad * 2
    o = [f'<svg xmlns="{SVG}" width="{W}" height="{H}"><rect width="{W}" height="{H}" fill="#203036"/>']
    for r, item in enumerate(spec["icons"]["list"]):
        for c in range(steps):
            p = (c + 0.5) / steps
            t = (r + p) * step
            x, y = pad + c * cell, pad + r * cell
            o.append(f'<rect x="{x+20}" y="{y+20}" width="{cell-40}" height="{cell-40}" fill="{spec["colors"]["tile"]}" '
                     f'stroke="{spec["colors"]["outline"]}" stroke-width="2"/>'
                     f'<g transform="translate({x+40} {y+40}) scale({(cell-80)/24:.4f})">'
                     f'{DRAW[item["id"]](spec, p, t).replace("pbm", f"pbm{r}{c}").replace("expcut", f"expcut{r}{c}").replace("hpcut", f"hpcut{r}{c}")}</g>'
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
        z, k, u, shine = 1.0, -1, 0.0, None
    else:
        z = 1 + spec["backdrop"]["driftZoom"] * (1 - math.cos(2 * math.pi * t / loop_length(spec))) / 2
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
    o.append(f'<image x="{W/2 - W*z/2:.2f}" y="{H/2 - H*z/2:.2f}" width="{W*z:.2f}" height="{H*z:.2f}" href="{spec["_backdrop"]}"/>')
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
    if t is not None and ic["list"][k]["id"] == "pal-exp-bonus" and 0.25 < u < 0.95:
        a = spec["animation"]["exp"]
        g = (u - 0.25) / 0.7
        xx = L["iconX"] + k * (size + ic["gap"]) + size * 0.78
        o.append(f'<text x="{xx:.1f}" y="{L["iconY"] - 6 - a["xpRise"]*g:.1f}" text-anchor="middle" font-family="Fira Sans" '
                 f'font-size="{a["xpSize"]}" font-weight="800" fill="{c["accent"]}" opacity="{math.sin(math.pi*min(1, g*1.3)):.3f}">{html.escape(a["xp"])}</text>')
    if line and t is not None:
        ln, a = spec["line"], weight(k)
        o.append(f'<text x="{W/2}" y="{L["lineY"] + ln["rise"]*(1 - a):.1f}" text-anchor="middle" font-family="Fira Sans" font-size="{ln["size"]}" '
                 f'font-weight="{ln["weight"]}" fill="{c["accent"]}" opacity="{a:.3f}">{html.escape(ic["list"][k]["line"])}</text>')
    o.append(spec["_corners"])
    o.append("</svg>")
    return "\n".join(o) + "\n"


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
    w = o["webp"]["width"]
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-threads", "3", "-framerate", str(fps), "-i", str(out / "%03d.png"),
                    "-vf", f"scale={w}:-2:flags=lanczos", "-c:v", "libwebp_anim", "-quality", str(o["webp"]["quality"]),
                    "-compression_level", "6", "-loop", "0", str(webp)], check=True)
    w = o["gif"]["width"]
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-threads", "3", "-framerate", str(fps), "-i", str(out / "%03d.png"),
                    "-vf", f"scale={w}:-2:flags=lanczos,split[a][b];[a]palettegen=max_colors={o['gif']['colors']}:stats_mode=full[p];"
                    "[b][p]paletteuse=dither=sierra2_4a", "-loop", "0", str(gif)], check=True)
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
    args = ap.parse_args()
    spec = load()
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
