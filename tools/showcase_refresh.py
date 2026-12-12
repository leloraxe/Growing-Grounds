#!/usr/bin/env python3
"""Rebuild local GG artwork from original vectors and the actual range module.

No game, save, network, publishing or package operations. Requires the already
installed Python/Pillow, Lua, Fira Sans and rsvg-convert. Native menu imagery
is opt-in through a reviewed, repository-relative manifest; never synthesized.
"""
from __future__ import annotations

import argparse
import base64
import hashlib
import html
import json
from pathlib import Path
import subprocess
import xml.etree.ElementTree as ET

from PIL import Image

import settings_board

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/showcase/refresh"
W, H = 1280, 720
WHITE, TURQ, MINT = "#ffffff", "#1ee8c2", "#9af5de"
MUTED, NAVY = "#a6c4d3", "#12263a"
ET.register_namespace("", "http://www.w3.org/2000/svg")
ET.register_namespace("xlink", "http://www.w3.org/1999/xlink")


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def values():
    # Uses the mod's pure calculation module, without UE4SS or any save access.
    lua = '''local R=dofile('src/range.lua');local c=dofile('config.lua')
local p=R.settings(c)
for _,k in ipairs({'growthPercentPerLevel','maxRangeBonusPercent','maxChestBonusSlots','startingPalboxBoxes','maxPalboxBoxes','maxTorchBonusPercent','maxPalExpBonusPercent','maxStructureHealthBonusPercent',
 'chestStartLevel','palboxStartLevel','torchStartLevel','palExpStartLevel','structureStartLevel'}) do
 print(k..'='..p[k]) end
for k,v in pairs(R.limits) do print('limit_'..k..'='..v) end
print('chestSlotStep='..R.chestSlotStep)
for l=1,35 do print(string.format('level=%d,%g,%d,%d',l,R.radius(35,l,c,35),R.storageBonus(l,c,35),R.palboxTotal(l,c,35))) end
for l=1,35 do print(string.format('torch=%d,%d',l,R.torchBonus(l,p.maxTorchBonusPercent,35))) end
for l=1,35 do print(string.format('small=%d,%d',l,R.palboxTotal(l,{startingPalboxBoxes=1,maxPalboxBoxes=16},35))) end
for l=1,35 do print(string.format('exp=%d,%g',l,R.palExpBonus(l,p.maxPalExpBonusPercent,35))) end
for l=1,35 do print(string.format('hp=%d,%g',l,R.structureHealthBonus(l,p.maxStructureHealthBonusPercent,35))) end
'''
    output = subprocess.check_output(["lua", "-"], input=lua, text=True, cwd=ROOT)
    result = {"levels": [], "small": [], "torch": [], "exp": [], "hp": []}
    for line in output.splitlines():
        key, value = line.split("=", 1)
        if key == "level":
            l, radius, chest, palbox = map(float, value.split(","))
            result["levels"].append({"level": int(l), "radius": radius,
                                     "chest": int(chest), "palbox": int(palbox)})
        elif key == "torch":
            result["torch"].append(list(map(int, value.split(","))))
        elif key in ("exp", "hp"):
            l, bonus = value.split(",")
            result[key].append([int(l), float(bonus)])
        elif key == "small":
            result["small"].append(list(map(int, value.split(","))))
        else:
            result[key] = float(value)
    expected = {"growthPercentPerLevel": 4, "maxRangeBonusPercent": 100,
                "maxChestBonusSlots": 25, "startingPalboxBoxes": 32, "maxPalboxBoxes": 64,
                "maxTorchBonusPercent": 350, "maxPalExpBonusPercent": 150, "maxStructureHealthBonusPercent": 350,
                "limit_maxPalExpBonusPercent": 350, "limit_maxStructureHealthBonusPercent": 1000,
                "limit_growthPercentPerLevel":20,"limit_maxRangeBonusPercent":300,
                "limit_maxChestBonusSlots":50,"limit_maxPalboxBoxes":96,"limit_maxTorchBonusPercent":1000,
                "limit_startLevel":34,"chestSlotStep":1,
                "chestStartLevel":10,"palboxStartLevel":1,"torchStartLevel":5,"palExpStartLevel":10,"structureStartLevel":5}
    for key, number in expected.items():
        if result[key] != number:
            raise SystemExit(f"Artwork must be reconciled: {key} changed from {number} to {result[key]}")
    return result


def text(x, y, content, size=28, color=WHITE, weight=500, italic=False, anchor="start"):
    return (f'<text x="{x}" y="{y}" font-family="Fira Sans" font-size="{size}" '
            f'font-weight="{weight}" font-style="{"italic" if italic else "normal"}" '
            f'fill="{color}" text-anchor="{anchor}">{html.escape(str(content))}</text>')


def background(w=W, h=H):
    # The settings board's ground (tools/settings_board.py), so every card is one family.
    return (f'<defs><radialGradient id="slate" cx="0.3" cy="0.2" r="1.05">'
            f'<stop offset="0" stop-color="{settings_board.BG_IN}"/><stop offset="0.5" stop-color="{settings_board.BG_MID}"/>'
            f'<stop offset="1" stop-color="{settings_board.BG_OUT}"/></radialGradient></defs>'
            f'<rect width="{w}" height="{h}" fill="url(#slate)"/>')


def rect(x, y, w, h, fill="none", stroke="none", sw=1, opacity=1):
    return (f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{fill}" '
            f'stroke="{stroke}" stroke-width="{sw}" opacity="{opacity}"/>')


def line(x1, y1, x2, y2, color=MINT, sw=2, opacity=1):
    return f'<path d="M{x1} {y1}L{x2} {y2}" fill="none" stroke="{color}" stroke-width="{sw}" opacity="{opacity}"/>'


def vector(relative, x, y, w, h, strip_tile=False):
    tree = ET.fromstring((ROOT / relative).read_text())
    if strip_tile:
        for child in list(tree):
            if child.tag.rsplit("}", 1)[-1] in ("rect", "defs"):
                tree.remove(child)
    tree.attrib.update(x=str(x), y=str(y), width=str(w), height=str(h))
    return ET.tostring(tree, encoding="unicode")


def gem(cx, cy, r=14):
    colors = ["#35dabd", "#74f2d8", "#06957c", "#14b89b"]
    points = [(cx,cy-r,cx-r,cy),(cx,cy-r,cx+r,cy),
              (cx-r,cy,cx,cy+r),(cx+r,cy,cx,cy+r)]
    return "".join(f'<path d="M{cx} {cy}L{a} {b}L{c} {d}Z" fill="{fill}"/>'
                   for (a,b,c,d),fill in zip(points,colors))


def top(title, subtitle, icon):
    return [background(), vector(icon, 66, 60, 44, 44),
            text(132, 101, title, 48, weight=600, italic=True),
            text(68, 150, subtitle, 26, MINT)]


def footer(content):
    return line(68, 645, 1212, 645, MUTED, 1, .3) + text(68, 685, content, 23, MUTED, italic=True)


CORNERS = "assets/showcase/refresh/board-corners.svg"
INSET = 0.95


def corners(w=W, h=H):
    # The mod's corner frame (shared with the settings board), placed as it is over the whole card.
    if f'color="{TURQ}"' not in (ROOT / CORNERS).read_text():
        raise SystemExit(f"{CORNERS} is not in Growing Grounds' accent {TURQ}")
    return vector(CORNERS, 0, 0, w, h)


def svg(name, body, description, w=W, h=H):
    # Content sits inside the corner frame: everything but the ground is drawn at 95% about the centre.
    ground = [part for part in body if part.startswith('<defs><radialGradient id="slate"')]
    rest = [part for part in body if part not in ground]
    body = ground + [f'<g transform="translate({w/2} {h/2}) scale({INSET}) translate({-w/2} {-h/2})">'] + rest + ['</g>', corners(w, h)]
    result = (f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
              f'width="{w}" height="{h}" viewBox="0 0 {w} {h}">\n'
              f'<title>Growing Grounds — {html.escape(name)}</title>\n'
              f'<desc>{html.escape(description)}</desc>\n' + "\n".join(body) + '\n</svg>\n')
    path = OUT / f"growing-grounds-{name}.svg"
    path.write_text(result)
    subprocess.run(["rsvg-convert", "-o", str(path.with_suffix(".png")), str(path)], check=True)
    return path


def range_card(data):
    body = top("A base that grows with you", "More room with every upgrade. A cap you choose.", "assets/base-range.svg")
    body += [text(66, 305, "+4%", 132, weight=700, italic=True),
             text(70, 354, "radius per upgrade", 34, TURQ, italic=True),
             text(70, 475, "+100%", 79, weight=700, italic=True),
             text(70, 520, "default maximum bonus", 30, TURQ, italic=True)]
    cx, cy, scale = 745, 542, 6.0
    arc = lambda r: f'M{cx} {cy-r}A{r} {r} 0 0 1 {cx+r} {cy}'
    body.append(f'<path d="{arc(70*scale)}L{cx} {cy}Z" fill="{TURQ}" fill-opacity=".08"/>')
    body.append(f'<path d="{arc(35*scale)}L{cx} {cy}Z" fill="{TURQ}" fill-opacity=".19"/>')
    for row in data["levels"][:26]:
        selected = row["level"] in (1, 11, 26)
        body.append(f'<path d="{arc(row["radius"]*scale)}" fill="none" stroke="{MINT if selected else TURQ}" '
                    f'stroke-width="{3 if selected else 1.4}" opacity="{1 if selected else .38}"/>')
    body += [line(cx, 106, cx, cy, MUTED, 1, .5), line(cx, cy, 1195, cy, MUTED, 1, .5), gem(cx, cy, 18)]
    for level in (1,11,26):
        radius = data["levels"][level-1]["radius"]
        x = cx+radius*scale
        body += [line(x,cy,x,cy+10), text(x,584,f"{radius:g} m",28,weight=600,italic=True,anchor="middle"),
                 text(x,617,f"Lv. {level}",23,MINT,italic=True,anchor="middle")]
    body.append(footer("Default 35 m base • Nearby bases may limit growth"))
    return svg("range",body,"Illustrated default radius: 35 m at level 1, 49 m at level 11, 70 m at level 26. No in-game boundary preview is depicted.")


# PK's empty Metal Chest at base level 19 on 2026-11-27, client 0.2.2-beta: 24 + 10 slots,
# "+10 slots" in the title bar.
CHEST_CAPTURE = "assets/showcase/growing-grounds-chest-empty.png"
CHEST_CROP = (9, 10, 562, 567)
CHEST_LEVEL, CHEST_BONUS, CHEST_NATIVE = 19, 10, 24
# Slot borders measured in CHEST_CAPTURE (first and last border pixel of each column and row).
CHEST_COLUMNS = [(36,107),(118,190),(201,272),(283,355),(366,437),(449,520)]
CHEST_ROWS = [(64,135),(147,218),(229,301),(312,383),(394,466),(477,548)]


def bonus_outline(pad=5):
    """Outline, in CHEST_CAPTURE pixels, around the slots after the native ones (PK, 2026-11-27)."""
    cols=len(CHEST_COLUMNS)
    if CHEST_NATIVE%cols: raise SystemExit("The bonus outline expects the native slots to fill whole rows.")
    first=CHEST_NATIVE//cols
    full,rest=divmod(CHEST_BONUS,cols)
    if first+full+(1 if rest else 0)>len(CHEST_ROWS): raise SystemExit("The capture has fewer rows than the bonus needs.")
    left,right=CHEST_COLUMNS[0][0]-pad,CHEST_COLUMNS[-1][1]+pad
    top=CHEST_ROWS[first][0]-pad
    if not rest: return [(left,top),(right,top),(right,CHEST_ROWS[first+full-1][1]+pad),(left,CHEST_ROWS[first+full-1][1]+pad)]
    step=CHEST_ROWS[first+full-1][1]+pad
    inner=CHEST_COLUMNS[rest-1][1]+pad
    bottom=CHEST_ROWS[first+full][1]+pad
    return [(left,top),(right,top),(right,step),(inner,step),(inner,bottom),(left,bottom)]


def chest_card(data):
    body = top("Room for every supply run", "Chest capacity grows across all base levels.", "assets/chest-bonus.svg")
    body += [text(66,308,"+18",134,weight=700,italic=True), text(70,356,"bonus slots by level 35",32,TURQ,italic=True)]
    # Every small square is one actual awarded bonus slot; one column per level.
    for i,row in enumerate(data["levels"]):
        for j in range(row["chest"]):
            body.append(rect(72+i*12,590-(j+1)*10,9,8,WHITE if row["level"]==CHEST_LEVEL else TURQ))
    body.append(line(68,593,490,593,MUTED,1.5))
    for level,label in [(1,"1"),(CHEST_LEVEL,str(CHEST_LEVEL)),(35,"35")]:
        x=76+(level-1)*12
        body += [line(x,593,x,602,MUTED),text(x,626,label,22,MINT,anchor="middle")]
    body += [text(520,626,"Base level",22,MUTED,italic=True),
             text(72+(CHEST_LEVEL-1)*12,574-CHEST_BONUS*10,f"+{CHEST_BONUS}",25,WHITE,600,True,anchor="middle")]
    # PK asked for the game's own Metal Chest window here: a capture at CHEST_LEVEL, cropped
    # to the window and scaled. Its one mark is the bonus-slot outline he asked for on 2026-11-27.
    if data["levels"][CHEST_LEVEL-1]["chest"]!=CHEST_BONUS:
        raise SystemExit(f"The Metal Chest capture shows 24 + {CHEST_BONUS} slots at level {CHEST_LEVEL}; the defaults no longer give {CHEST_BONUS}.")
    left,upper,right,lower=CHEST_CROP
    window=OUT/"growing-grounds-chest-window.png"
    Image.open(ROOT/CHEST_CAPTURE).crop(CHEST_CROP).save(window)
    h=430
    w=round((right-left)*h/(lower-upper))
    x0,y0=1212-w,188
    body.append(f'<image x="{x0}" y="{y0}" width="{w}" height="{h}" preserveAspectRatio="none" '
                f'xlink:href="data:image/png;base64,{base64.b64encode(window.read_bytes()).decode()}"/>')
    # The only mark on the capture: a turquoise outline around the bonus slots.
    sx,sy=w/(right-left),h/(lower-upper)
    points=" ".join(f"{x0+(x-left)*sx:.1f},{y0+(y-upper)*sy:.1f}" for x,y in bonus_outline())
    body.append(f'<polygon points="{points}" fill="none" stroke="{TURQ}" stroke-width="3" stroke-linejoin="round"/>')
    body.append(footer("Default progression • Occupied extra slots are kept when lowering the cap"))
    return svg("chests",body,f"18 bonus slots spread across 35 levels; {CHEST_BONUS} bonus slots at level {CHEST_LEVEL}. The empty Metal Chest window is a game capture at base level {CHEST_LEVEL} ({CHEST_NATIVE} + {CHEST_BONUS} slots, \"+{CHEST_BONUS} slots\" in its title bar), cropped and scaled; a turquoise outline marks the {CHEST_BONUS} bonus slots.")


def palbox_card(data):
    body = top("Let your Pal collection grow", "Choose your starting boxes and your total capacity.", "assets/palbox-bonus.svg")
    # Endpoints are regular Palbox boxes, one small cell per whole box.
    for total,x,y in [(32,84,310),(64,732,310)]:
        for i in range(total):
            row,col=divmod(i,8)
            body.append(rect(x+col*47,y+row*31,36,22,TURQ if i>=32 else "#42677b",MINT if i<32 else TURQ,1.2))
    body += [text(82,260,"32",100,weight=700,italic=True),text(222,256,"starting boxes",31,MINT,italic=True),
             text(730,260,"64",100,weight=700,italic=True),text(875,256,"total boxes",31,TURQ,italic=True),
             text(84,591,"Level 1",26,MINT,italic=True),text(732,591,"Level 35",26,MINT,italic=True),
             line(522,408,655,408,TURQ,4), '<path d="M636 394L655 408L636 422" fill="none" stroke="#1ee8c2" stroke-width="4"/>',
             text(587,467,"Whole boxes",24,MINT,anchor="middle"),text(587,499,"unlock gradually",24,MINT,anchor="middle")]
    body.append(footer("Default settings • A smaller start is possible: 1 → 16 • Global Palbox unchanged"))
    return svg("palbox",body,"Illustrated default regular Palbox capacity: 32 starting boxes and 64 total at level 35. The cap includes the start; it is not 64 extra boxes. Not a game screenshot.")

# PK's Base Level Reward screen at base level 23 on 2026-11-28, client cfc56f8: Torch Burn Time
# 230% to 240% in the reward grid; the card shows that one cell (TORCH_CELL).
TORCH_CAPTURE = "assets/showcase/growing-grounds-torch-rewards.png"
TORCH_LEVEL, TORCH_NOW, TORCH_NEXT = 23, 230, 240


def torch_card(data):
    body = top("Torches that burn longer", "Burn time grows with every base level.", "assets/torch-bonus.svg")
    torch = dict(data["torch"])
    if (torch[TORCH_LEVEL], torch[TORCH_LEVEL+1]) != (TORCH_NOW, TORCH_NEXT):
        raise SystemExit(f"The reward capture shows {TORCH_NOW}% then {TORCH_NEXT}% at level {TORCH_LEVEL}; the defaults now give {torch[TORCH_LEVEL]}% then {torch[TORCH_LEVEL+1]}%.")
    last = int(data["maxTorchBonusPercent"])
    body += [text(66,300,f"+{last}%",132,weight=700,italic=True),
             text(70,350,"burn time by level 35",32,TURQ,italic=True),
             text(70,396,f"{(100+last)/100:g} \u00d7 the native time",28,MINT,italic=True)]
    # One column per base level, as tall as the bonus that level awards; the captured level is white.
    left, base, unit = 600, 410, 190/last
    for level in range(1,36):
        x=left+(level-1)*17.5
        height=torch[level]*unit
        body.append(rect(round(x,1),round(base-height,1),13,round(height,1),WHITE if level==TORCH_LEVEL else TURQ))
    body.append(line(left-6,base+3,left+35*17.5,base+3,MUTED,1.5))
    for level in (1,TORCH_LEVEL,35):
        x=left+(level-1)*17.5+6.5
        body += [line(x,base+3,x,base+12,MUTED),text(x,base+38,str(level),22,MINT,anchor="middle")]
    body += [text(left+(TORCH_LEVEL-1)*17.5+6.5,base-torch[TORCH_LEVEL]*unit-14,f"+{TORCH_NOW}%",25,WHITE,600,True,anchor="middle"),
             text(left+17*17.5,base+38,"Base level",22,MUTED,italic=True,anchor="middle")]
    cell_capture(body, "torch", TORCH_CAPTURE, TORCH_CELL, f"In the game's reward screen at base level {TORCH_LEVEL}")
    body += [text(68,510,"Torch, Wall Torches,",25,MUTED,italic=True),text(68,543,"Candle Stand, Fire Stand,",25,MUTED,italic=True),
             text(68,576,"Fireplaces \u2014 not lamps",25,MUTED,italic=True),text(68,609,"or campfires.",25,MUTED,italic=True)]
    body.append(footer("Default progression \u2022 Inside your bases only \u2022 0 turns it off"))
    return svg("torch",body,f"Torch burn time bonus spread across 35 base levels: +{last}% at level 35 by default, {TORCH_NOW}% at level {TORCH_LEVEL}. The Base Level Reward screen is a game capture at base level {TORCH_LEVEL} (Torch Burn Time {TORCH_NOW}% to {TORCH_NEXT}%), cropped; not an imitation.")


GRID_CAPTURE = "assets/showcase/growing-grounds-grid-24.png"
EXP_CELL = (26, 230, 366, 264)        # "Base Pal EXP 48% >> 50%"
STRUCTURE_CELL = (374, 230, 714, 264)  # "Structure Health 240% >> 250%"
TORCH_CELL = (504, 196, 844, 230)      # "Torch Burn Time 230% >> 240%", in TORCH_CAPTURE
GRID_LEVEL = 24


def bars(body, series, highlight, label, left=600, base=410, top_px=190):
    # One column per base level, as tall as the bonus that level awards; the captured level is white.
    last = series[35]
    unit = top_px / last
    for level in range(1, 36):
        x = left + (level - 1) * 17.5
        height = series[level] * unit
        body.append(rect(round(x, 1), round(base - height, 1), 13, round(height, 1), WHITE if level == highlight else TURQ))
    body.append(line(left - 6, base + 3, left + 35 * 17.5, base + 3, MUTED, 1.5))
    for level in (1, highlight, 35):
        x = left + (level - 1) * 17.5 + 6.5
        body += [line(x, base + 3, x, base + 12, MUTED), text(x, base + 38, str(level), 22, MINT, anchor="middle")]
    body += [text(left + (highlight - 1) * 17.5 + 6.5, base - series[highlight] * unit - 14, label, 25, WHITE, 600, True, anchor="middle"),
             text(left + 17 * 17.5, base + 38, "Base level", 22, MUTED, italic=True, anchor="middle")]


def cell_capture(body, name, source, box, caption, y=500, scale=1.5):
    # One cell of the game's own reward screen, cropped and left otherwise untouched: each card shows
    # only its own reward, so the grid never repeats from card to card.
    crop = OUT / f"growing-grounds-{name}-window.png"
    Image.open(ROOT / source).crop(box).save(crop)
    w = round((box[2] - box[0]) * scale)
    h = round((box[3] - box[1]) * scale)
    body.append(text(1212, y - 14, caption, 22, MUTED, italic=True, anchor="end"))
    body.append(f'<image x="{1212-w}" y="{y}" width="{w}" height="{h}" preserveAspectRatio="none" '
                f'xlink:href="data:image/png;base64,{base64.b64encode(crop.read_bytes()).decode()}"/>')


def expected_grid(series, now, following, what):
    if (series[GRID_LEVEL], series[GRID_LEVEL + 1]) != (now, following):
        raise SystemExit(f"The reward capture shows {what} {now}% then {following}% at level {GRID_LEVEL}; "
                         f"the defaults now give {series[GRID_LEVEL]}% then {series[GRID_LEVEL+1]}%.")


def palexp_card(data):
    series = {l: b for l, b in data["exp"]}
    expected_grid(series, 48, 50, "Base Pal EXP")
    last = int(data["maxPalExpBonusPercent"])
    body = top("Pals that learn on the job", "Base Pals earn more EXP with every base level.", "assets/pal-exp-bonus.svg")
    body += [text(66, 300, f"+{last}%", 132, weight=700, italic=True),
             text(70, 350, "EXP by level 35", 32, TURQ, italic=True)]
    bars(body, series, GRID_LEVEL, f"+{series[GRID_LEVEL]:g}%")
    cell_capture(body, "palexp", GRID_CAPTURE, EXP_CELL, f"In the game's reward screen at base level {GRID_LEVEL}")
    body += [text(68, 510, "Pals working at a base.", 25, MUTED, italic=True),
             text(68, 543, "EXP items give what", 25, MUTED, italic=True),
             text(68, 576, "the game gives.", 25, MUTED, italic=True)]
    body.append(footer("Default progression \u2022 Inside your bases only \u2022 0 turns it off"))
    return svg("palexp", body, f"Base Pal EXP bonus across 35 base levels: +{last}% at level 35 by default, {series[GRID_LEVEL]:g}% at level {GRID_LEVEL}. The Base Level Reward screen is a game capture at base level {GRID_LEVEL}, cropped; not an imitation.")


def structure_card(data):
    series = {l: b for l, b in data["hp"]}
    expected_grid(series, 240, 250, "Structure Health")
    last = int(data["maxStructureHealthBonusPercent"])
    body = top("Walls that hold", "Structure HP grows with every base level.", "assets/structure-health.svg")
    body += [text(66, 300, f"+{last}%", 132, weight=700, italic=True),
             text(70, 350, "structure HP by level 35", 32, TURQ, italic=True),
             text(70, 396, f"{(100+last)/100:g} \u00d7 the native HP", 28, MINT, italic=True)]
    bars(body, series, GRID_LEVEL, f"+{series[GRID_LEVEL]:g}%")
    cell_capture(body, "structure", GRID_CAPTURE, STRUCTURE_CELL, f"In the game's reward screen at base level {GRID_LEVEL}")
    body += [text(68, 510, "What you build", 25, MUTED, italic=True),
             text(68, 543, "inside your bases.", 25, MUTED, italic=True)]
    body.append(footer("Default progression \u2022 Inside your bases only \u2022 0 turns it off"))
    return svg("structure", body, f"Structure HP bonus across 35 base levels: +{last}% at level 35 by default, {series[GRID_LEVEL]:g}% at level {GRID_LEVEL}. The Base Level Reward screen is a game capture at base level {GRID_LEVEL}, cropped; not an imitation.")


SETTINGS_BOARD = {
    "file": "growing-grounds-settings",
    "corners": "board-corners.svg",
    "accent": TURQ, "accent_soft": MINT,
    "title": "Your world. Your pace.",
    "subtitle": "13 controls in World Settings: the bonuses.",
    "note": ["World Settings for local worlds", "config.lua for dedicated servers"],
}


def settings_card(data):
    # The shared settings board (tools/settings_board.py, from Reprisal), with the values the code gives.
    def pct(v): return f"+{v:g}%"
    def icon(name): return str(ROOT / "assets" / f"{name}.svg")  # the icons the game shows on the reward rows
    rows = [
        (icon("base-range"), "Range bonus per base upgrade", f"+{data['growthPercentPerLevel']:g}%", data["growthPercentPerLevel"], 0, data["limit_growthPercentPerLevel"], ("Off", pct(data["limit_growthPercentPerLevel"]))),
        (icon("base-range"), "Maximum range bonus", pct(data["maxRangeBonusPercent"]), data["maxRangeBonusPercent"], 0, data["limit_maxRangeBonusPercent"], ("Off", pct(data["limit_maxRangeBonusPercent"]))),
        (icon("chest-bonus"), "Maximum bonus chest slots", f"{data['maxChestBonusSlots']:g}", data["maxChestBonusSlots"], 0, data["limit_maxChestBonusSlots"], ("Off", f"{data['limit_maxChestBonusSlots']:g}")),
        (icon("palbox-bonus"), "Starting Palbox boxes", f"{data['startingPalboxBoxes']:g}", data["startingPalboxBoxes"], 1, data["limit_maxPalboxBoxes"], ("1", f"{data['limit_maxPalboxBoxes']:g}")),
        (icon("palbox-bonus"), "Maximum total Palbox boxes", f"{data['maxPalboxBoxes']:g}", data["maxPalboxBoxes"], 1, data["limit_maxPalboxBoxes"], ("1", f"{data['limit_maxPalboxBoxes']:g}")),
        (icon("torch-bonus"), "Maximum torch burn time bonus", pct(data["maxTorchBonusPercent"]), data["maxTorchBonusPercent"], 0, data["limit_maxTorchBonusPercent"], ("Off", pct(data["limit_maxTorchBonusPercent"]))),
        (icon("pal-exp-bonus"), "Maximum base Pal EXP bonus", pct(data["maxPalExpBonusPercent"]), data["maxPalExpBonusPercent"], 0, data["limit_maxPalExpBonusPercent"], ("Off", pct(data["limit_maxPalExpBonusPercent"]))),
        (icon("structure-health"), "Maximum structure health bonus", pct(data["maxStructureHealthBonusPercent"]), data["maxStructureHealthBonusPercent"], 0, data["limit_maxStructureHealthBonusPercent"], ("Off", pct(data["limit_maxStructureHealthBonusPercent"]))),
    ]
    board = dict(SETTINGS_BOARD, rows=[{"icon": i, "name": n, "value": v, "at": at, "low": lo, "high": hi, "ends": e}
                                       for i, n, v, at, lo, hi, e in rows])
    settings_board.draw(board, OUT)
    return OUT / "growing-grounds-settings.svg"


SETTINGS_START_BOARD = dict(SETTINGS_BOARD, file="growing-grounds-settings-start", title="Your world. Your pace.",
                            subtitle="13 controls in World Settings: when each bonus starts.")


def settings_start_card(data):
    # The other five World Settings rows: the base level each bonus starts from (the game shows them as "Lv N").
    def icon(name): return str(ROOT / "assets" / f"{name}.svg")
    top = data["limit_startLevel"]
    rows = [(icon(i), n, f"Lv {data[k]:g}", data[k], 1, top, ("Lv 1", f"Lv {top:g}")) for i, n, k in (
        ("chest-bonus", "Chest slot bonus start level", "chestStartLevel"),
        ("palbox-bonus", "Palbox boxes start level", "palboxStartLevel"),
        ("torch-bonus", "Torch burn time bonus start level", "torchStartLevel"),
        ("pal-exp-bonus", "Base Pal EXP bonus start level", "palExpStartLevel"),
        ("structure-health", "Structure health bonus start level", "structureStartLevel"))]
    board = dict(SETTINGS_START_BOARD, rows=[{"icon": i, "name": n, "value": v, "at": at, "low": lo, "high": hi, "ends": e}
                                             for i, n, v, at, lo, hi, e in rows])
    settings_board.draw(board, OUT)
    return OUT / "growing-grounds-settings-start.svg"


# The banner is the Nexus card, so its corners are its own, not board-corners.svg (PK, 2026-12-11: "when hovered, the do
# touch the 4 corners"). On hover Nexus zooms the card's picture 1.046 about its centre and crops it to the card's
# 235 x 131 frame (object-fit cover), measured on PK's profile page; the stroke's outer edge sits on that cut. Same
# shape as the family's (PUBLICATION.md "Coins en L"): 45 px arms, stroke 4.5, opacity 0.85. Recipe shared with
# Reprisal (tools/banner.py) and Palished (.local/card-corners-20261211/build.py). The boards keep 51 px corners.
CARD_W, CARD_H, CARD_HOVER = 235, 131, 1.046
CARD_ARM, CARD_STROKE, BOARD_CORNER = 45, 4.5, 51


def card_corners(w, h):
    """The card's L corners, and the corner point (the stroke's middle) from the left/right and top/bottom edges."""
    shown = max(CARD_W / w, CARD_H / h) * CARD_HOVER
    cx, cy = (w - CARD_W / shown) / 2 + CARD_STROKE / 2, (h - CARD_H / shown) / 2 + CARD_STROKE / 2
    lines = []
    for sx, sy in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
        x, y = (cx if sx > 0 else w - cx), (cy if sy > 0 else h - cy)
        lines.append('<polyline points="%.2f,%.2f %.2f,%.2f %.2f,%.2f"/>' % (x + sx * CARD_ARM, y, x, y, x, y + sy * CARD_ARM))
    return ('<g xmlns="http://www.w3.org/2000/svg" fill="none" stroke="%s" stroke-width="%s" stroke-opacity="0.85">%s</g>'
            % (TURQ, CARD_STROKE, "".join(lines))), cx, cy


def compose_banner(panel, path, historical=False, backdrop=None):
    # Preserve the original lettering and mark. PK requested a larger menu,
    # no surrounding frame, and no visible capture/provenance slogan.
    source=(ROOT/"assets/showcase/source/legacy-20261110/banner-1920.svg").read_text()
    # The template's slate ground and the mark's shadow take the cards' bluish green (PK, 2026-12-09, option E).
    for old,new in (("#49627c",settings_board.BG_IN),("#293e54",settings_board.BG_MID),("#0c1c2b",settings_board.BG_OUT)):
        if source.count(old)!=(2 if old=="#0c1c2b" else 1):
            raise SystemExit("Review the changed original banner colours before composing.")
        source=source.replace(old,new)
    tree=ET.fromstring(source)
    original=list(tree)
    if len(original)!=21 or not original[17].tag.endswith("image"):
        raise SystemExit("Review the changed original banner template before composing.")
    for child in original[4:]:
        tree.remove(child)
    if backdrop:
        # A real game landscape instead of the slate ground (PK, 2026-12-11: "The design is extremetly good", draft C of
        # .local/banner-backdrop-20261211/): his clearing's cliff, saturated x1.35, a little contrast, softened (blur 3),
        # under a shade that is dark behind the lettering and almost clear behind the window. Nothing is painted in.
        ground=OUT/"growing-grounds-backdrop.png"
        subprocess.run(["magick",str(backdrop),"-resize","1920x1080^","-gravity","center","-extent","1920x1080",
                        "-modulate","100,135,100","-sigmoidal-contrast","4,45%","-blur","0x3",str(ground)],check=True)
        S="{http://www.w3.org/2000/svg}"
        shade=ET.SubElement(original[2],S+"linearGradient",{"id":"shade","x1":"0","y1":"0","x2":"1","y2":"0"})
        for offset,opacity in (("0","0.72"),("0.42","0.45"),("0.7","0.12"),("1","0.05")):
            ET.SubElement(shade,S+"stop",{"offset":offset,"stop-color":"#071c20","stop-opacity":opacity})
        tree.remove(original[3])
        tree.insert(3,ET.Element(S+"image",{"x":"0","y":"0","width":"1920","height":"1080",
            "{http://www.w3.org/1999/xlink}href":"data:image/png;base64,"+base64.b64encode(ground.read_bytes()).decode()}))
        tree.insert(4,ET.Element(S+"rect",{"width":"1920","height":"1080","fill":"url(#shade)"}))
    # The lettering and the menu at 92% about the centre, as inside the boards' 51 px corners, then grown with the
    # card's corners by the frame's height (x 1.042, as Reprisal's banner).
    frame,cx,cy=card_corners(1920,1080)
    grow=(1080-2*cy)/(1080-2*BOARD_CORNER)
    inner=ET.SubElement(tree,"{http://www.w3.org/2000/svg}g",{"transform":f"translate(960 540) scale({.92*grow:.5f}) translate(-960 -540)"})
    brand=ET.SubElement(inner,"{http://www.w3.org/2000/svg}g",{"transform":"translate(10 54) scale(.9)"})
    brand.extend(original[4:16])
    ET.SubElement(inner,"{http://www.w3.org/2000/svg}image",{
        "x":"935","y":"12","width":"965","height":"1056",
        "preserveAspectRatio":"xMidYMid meet",
        "{http://www.w3.org/1999/xlink}href":"data:image/png;base64,"+base64.b64encode(panel.read_bytes()).decode()})
    tree.append(ET.fromstring(frame))
    tree.find("{http://www.w3.org/2000/svg}title").text="Growing Grounds — banner"+(" historical layout reference" if historical else "")
    tree.find("{http://www.w3.org/2000/svg}desc").text=("Original GG lettering and mark, scaled to 90%, beside an enlarged native UMG render. "
        "No surrounding frame or visible capture caption. Menu contents are unedited. "+
        ("Historical menu used only to review the layout; not the current candidate." if historical else "Current candidate menu."))
    path.write_text(ET.tostring(tree,encoding="unicode")+"\n")
    subprocess.run(["rsvg-convert","-o",str(path.with_suffix(".png")),str(path)],check=True)
    return path


def hero(manifest_path, data):
    manifest=json.loads(manifest_path.read_text())
    if manifest.get("kind") != "native-umg-render" or not manifest.get("visually_reviewed"):
        raise SystemExit("Hero requires a visually inspected native UMG render.")
    native=(ROOT/manifest["file"]).resolve()
    if not native.is_relative_to(ROOT) or sha(native)!=manifest["sha256"]:
        raise SystemExit("Native image must be within this checkout and match its reviewed hash.")
    im=Image.open(native)
    if im.format!="PNG": raise SystemExit("Convert and review the native export before composition.")
    values_path=(ROOT/manifest["values_file"]).resolve()
    if not values_path.is_relative_to(ROOT) or sha(values_path)!=manifest["values_sha256"]:
        raise SystemExit("Native value evidence must match the reviewed hash.")
    observed={parts[0]:parts[1:] for row in values_path.read_text().splitlines() if (parts:=row.split('\t'))}
    level=int(observed["base_level"][0])
    if not 1<=level<35:
        raise SystemExit("Review the native upgrade level before composition.")
    current, following=data["levels"][level-1:level+1]
    expected={"Base Range Bonus":[round((v["radius"]/35-1)*100) for v in (current,following)],
              "Bonus Chest Slots":[v["chest"] for v in (current,following)],
              "Palbox Boxes":[v["palbox"] for v in (current,following)]}
    for label,numbers in expected.items():
        if list(map(int,observed[label]))!=numbers:
            raise SystemExit(f"Native {label} differs from the illustrated defaults: {observed[label]} vs {numbers}")
    crop=tuple(manifest["crop_xyxy"])
    if not (0<=crop[0]<crop[2]<=im.width and 0<=crop[1]<crop[3]<=im.height):
        raise SystemExit("Invalid native crop bounds")
    panel=OUT/"growing-grounds-rewards.png"
    im.crop(crop).save(panel)
    backdrop=None
    if manifest.get("backdrop"):
        backdrop=(ROOT/manifest["backdrop"]["file"]).resolve()
        if not backdrop.is_relative_to(ROOT) or sha(backdrop)!=manifest["backdrop"]["sha256"]:
            raise SystemExit("The banner's backdrop must be within this checkout and match its reviewed hash.")
    return compose_banner(panel,OUT/"growing-grounds-banner.svg",backdrop=backdrop)


# The cards PK still lists (2026-12-11: every image removed but the World Settings card, "they're not pretty"). The
# others keep their 0.2.4 captures and stop on 0.2.5 defaults; they are no longer published.
CARDS = ("range", "chest", "palbox", "torch", "palexp", "structure", "settings", "settings-start")
LISTED = ("settings", "settings-start")


def build(manifest=None, cards=CARDS):
    OUT.mkdir(parents=True,exist_ok=True)
    if manifest is None and (OUT/"native.json").is_file():
        manifest=(OUT/"native.json").resolve()
    data=values()
    drawers=dict(zip(CARDS,(range_card,chest_card,palbox_card,torch_card,palexp_card,structure_card,settings_card,settings_start_card)))
    paths=[drawers[name](data) for name in cards]
    if manifest: paths.insert(0,hero(manifest,data))
    approval_path=OUT/"approvals.json"
    approvals=json.loads(approval_path.read_text())["assets"] if approval_path.exists() else {}
    approval_status={}
    for name,item in approvals.items():
        approval_status[name]="approved locally; not published" if all(sha(ROOT/p)==digest for p,digest in item["files"].items()) else "changed since approval; review required"
    receipt={"state":"Listing for 0.2.5-beta: banner from the native level-24 render of 2026-12-11 with the card's hover corners, and "+", ".join(cards)+" card(s); not published", "approval_status":approval_status,
             "policy_commit":subprocess.check_output(["git","log","-1","--format=%H","--","src/range.lua","config.lua"],cwd=ROOT,text=True).strip(),
             "source_hashes":{p:sha(ROOT/p) for p in ["src/range.lua","config.lua","assets/identity/wordmark.svg","assets/identity/icon.svg","assets/showcase/source/legacy-20261110/banner-1920.svg"]},
             "values":data,"native_manifest":str(manifest.relative_to(ROOT)) if manifest else None,
             "outputs":{str(p.relative_to(ROOT)):sha(p) for svgpath in paths for p in [svgpath,svgpath.with_suffix('.png')]}}
    if manifest:
        receipt["native_manifest_sha256"]=sha(manifest)
        receipt["outputs"]["assets/showcase/refresh/growing-grounds-rewards.png"]=sha(OUT/"growing-grounds-rewards.png")
    (OUT/"build-receipt.json").write_text(json.dumps(receipt,indent=2,sort_keys=True)+"\n")
    print(json.dumps({"cards":len(paths),"native_hero":bool(manifest),"output":"assets/showcase/refresh"}))


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--native-manifest",type=Path)
    parser.add_argument("--cards",nargs="*",choices=CARDS,default=list(LISTED),help="cards to draw beside the banner (default: the listed ones)")
    args=parser.parse_args()
    build(args.native_manifest.resolve() if args.native_manifest else None, tuple(args.cards))
