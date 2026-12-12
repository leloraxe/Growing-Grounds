#!/usr/bin/env python3
"""The listing's World Settings picture: the game's own list, a few rows, then a fade, so it reads as a long list
(PK, 2026-12-11: "merge them, change the background ... present a few custom settings and have a fade out ... present
clearly its a long list"). Everything is in settings_list.json beside this file; the values come from the mod's code
(src/range.lua and config.lua, through showcase_refresh.values()), never typed here.
Usage: python3 tools/settings_list/render_settings_list.py      -> assets/showcase/refresh/<file>.svg and .png"""
import json, os, re, subprocess, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools"))
import showcase_refresh, settings_board          # values from the code; the board's text and diamond helpers
from settings_board import text, diamond, esc

OUT = ROOT / "assets/showcase/refresh"


def beside(file):
    """A picture the SVG draws, named from the SVG's own folder: no machine path goes into the public file."""
    return os.path.relpath(ROOT / file, OUT)


def range_icon():
    """The range icon as the banner draws it at rest: the game's diamond with a round hole (one shape)."""
    sys.path.insert(0, str(ROOT / "tools/banner"))
    import render_banner
    shape = render_banner.ic_range(render_banner.load(), 0, None)
    path = OUT / "icon-range.svg"
    path.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">{shape}</svg>\n')
    return path


def icon(spec, name, x, y):
    src = range_icon() if name == "range" else ROOT / "assets" / f"{name}.svg"
    inner = re.sub(r"(?s)^.*?<svg[^>]*>|</svg>\s*$", "", Path(src).read_text())
    inner = re.sub(r"(?s)<title>.*?</title>", "", inner)
    inner = re.sub(r'#fff(fff)?\b', spec["colors"]["accent"], inner).replace('"white"', '"%s"' % spec["colors"]["accent"])
    return f'<g transform="translate({x} {y}) scale(1.25)">{inner}</g>'


def picture(spec, data):
    W, H = spec["canvas"]
    c, L, b = spec["colors"], spec["list"], spec["backdrop"]
    o = [f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="{W}" height="{H}" viewBox="0 0 {W} {H}">',
         '<defs>'
         f'<filter id="soft" x="-5%" y="-5%" width="110%" height="110%"><feGaussianBlur stdDeviation="{b["blur"]}"/></filter>'
         f'<linearGradient id="fade" x1="0" y1="{L["fadeFrom"]}" x2="0" y2="{L["fadeTo"]}" gradientUnits="userSpaceOnUse">'
         '<stop offset="0" stop-color="#fff"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>'
         f'<mask id="listfade" maskUnits="userSpaceOnUse" x="0" y="0" width="{W}" height="{H}"><rect width="{W}" height="{H}" fill="url(#fade)"/></mask>'
         '</defs>',
         f'<image href="{esc(beside(b["file"]))}" x="-40" y="-24" width="{W + 80}" height="{H + 48}" preserveAspectRatio="xMidYMid slice" filter="url(#soft)"/>',
         f'<rect width="{W}" height="{H}" fill="{b["shadeColor"]}" fill-opacity="{b["shade"]}"/>']
    t = spec["title"]
    o.append(text(t["x"], t["y"], t["text"], t["size"], c["ink"], 700, italic=True))
    if spec["subtitle"]["text"]:   # PK, 2026-12-11: none, and no count anywhere in the picture
        o.append(text(t["x"], spec["subtitle"]["y"], spec["subtitle"]["text"], spec["subtitle"]["size"], c["accentSoft"], 500))
    n = spec["note"]
    for i, line in enumerate(n["lines"]):
        o.append(text(L["x"] + L["width"], n["y"] + i * 28, line, n["size"], c["muted"], anchor="end", italic=True))
    rows = []
    for i, r in enumerate(spec["rows"]):
        y = L["top"] + i * (L["row"] + L["gap"])
        if y > H:
            break
        x, w = L["x"], L["width"]
        v = data[r["key"]]
        hi = data["limit_" + r["limit"]]
        rows.append(f'<rect x="{x}" y="{y}" width="{w}" height="{L["row"]}" fill="{c["band"]}" fill-opacity="0.62"/>'
                    f'<rect x="{x}" y="{y}" width="{w}" height="1" fill="{c["ink"]}" fill-opacity="0.08"/>')
        mid = y + L["row"] / 2
        rows.append(icon(spec, r["icon"], x + 20, mid - 15))
        rows.append(text(x + 70, mid + 10, r["name"], L["nameSize"], c["ink"], 500))
        s0, s1 = x + L["slider"][0], x + L["slider"][1]
        kx = s0 + 11 + (v - r["low"]) / float(hi - r["low"]) * (s1 - s0 - 22)
        rows.append(f'<line x1="{s0}" y1="{mid}" x2="{s1}" y2="{mid}" stroke="{c["rest"]}" stroke-opacity="0.6" stroke-width="3"/>'
                    f'<line x1="{s0}" y1="{mid}" x2="{kx:.1f}" y2="{mid}" stroke="{c["ink"]}" stroke-width="3"/>')
        rows.append(diamond(kx, mid, 11, c["ink"], b["shadeColor"]) + diamond(kx, mid, 4, c["accent"]))
        rows.append(text(x + w - 22, mid + 11, r["format"].format(f"{v:g}"), L["valueSize"], c["accent"], 700, "end"))
    o.append(f'<g mask="url(#listfade)">{"".join(rows)}</g>')
    sb, top, bottom = spec["scrollbar"], L["top"], L["fadeTo"]
    thumb = (bottom - top) * sb["shown"] / spec["total"]
    o.append(f'<rect x="{sb["x"]}" y="{top}" width="{sb["width"]}" height="{bottom - top}" fill="{c["rest"]}" fill-opacity="0.35"/>'
             f'<rect x="{sb["x"]}" y="{top}" width="{sb["width"]}" height="{thumb:.1f}" fill="{c["ink"]}" fill-opacity="0.85"/>')
    o.append(f'<image href="{esc(beside(spec["corners"]))}" x="0" y="0" width="{W}" height="{H}"/>')
    o.append("</svg>")
    return "\n".join(o) + "\n"


def main():
    spec = json.loads((HERE / "settings_list.json").read_text())
    data = showcase_refresh.values()
    if spec["total"] != 13:
        raise SystemExit("the spec's total must match the World Settings rows of src/range.lua")
    svg = OUT / (spec["file"] + ".svg")
    svg.write_text(picture(spec, data))
    subprocess.run(["rsvg-convert", "-o", str(svg.with_suffix(".png")), str(svg)], check=True)
    print(svg.with_suffix(".png").relative_to(ROOT))


if __name__ == "__main__":
    main()
