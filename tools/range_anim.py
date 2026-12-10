#!/usr/bin/env python3
"""Film the base range animation (tools/range-anim/page.html, three.js) and write it as GIF and animated WebP.

PK, 2026-12-09: the range card becomes an animation, the base's circle growing level by level, the gain per level
dead centre, no corner frame. The numbers come from the mod's own code (showcase_refresh.values(): src/range.lua and
config.lua); the script stops if the page's growth rule no longer gives the radii the code computes.

Renders on the processor (headless Brave, SwiftShader) at nice 19 on cores 1-3, so a game in play is not disturbed.
Frames go to .local/range-anim/frames (not kept in git). Needs node, brave, ffmpeg, Pillow, and network access
for three.js (pinned on jsDelivr, as the Beryl intro).

Usage: python3 tools/range_anim.py [--bg green|blue] [--fps 25] [--frames-only]
"""
import argparse
import json
import shutil
import subprocess
from pathlib import Path

from PIL import Image

import showcase_refresh

ROOT = Path(__file__).resolve().parents[1]
PAGE = ROOT / "tools/range-anim/page.html"
FRAMES = ROOT / ".local/range-anim/frames"
OUT = ROOT / "assets/showcase/refresh/growing-grounds-range-anim"
NATIVE_RADIUS = 35


def check(data):
    growth, cap = data["growthPercentPerLevel"], data["maxRangeBonusPercent"]
    for row in data["levels"]:
        expected = NATIVE_RADIUS * (1 + min((row["level"] - 1) * growth, cap) / 100)
        if abs(row["radius"] - expected) > 1e-6:
            raise SystemExit(f"The page's growth rule no longer matches src/range.lua at level {row['level']}: "
                             f"{row['radius']} m, the page would draw {expected:g} m.")
    return growth, cap


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--bg", choices=["green", "blue"], default="green")
    parser.add_argument("--fps", type=int, default=25)   # 25: a whole number of hundredths per GIF frame
    parser.add_argument("--frames-only", action="store_true")
    args = parser.parse_args()

    growth, cap = check(showcase_refresh.values())
    query = f"growth={growth:g}&max={cap:g}&base={NATIVE_RADIUS}&bg={args.bg}"
    shutil.rmtree(FRAMES, ignore_errors=True)
    subprocess.run(["nice", "-n", "19", "taskset", "-c", "1-3", "node", str(ROOT / "tools/range-anim/rig.mjs"), "anim",
                    str(PAGE), str(FRAMES), f"--fps={args.fps}", f"--query={query}"], check=True)
    if args.frames_only:
        return
    timing = json.loads((FRAMES / "timing.json").read_text())
    frames = sorted(FRAMES.glob("f*.png"))

    gif = OUT.with_suffix(".gif")
    subprocess.run(["nice", "-n", "19", "ffmpeg", "-y", "-loglevel", "error", "-threads", "3", "-framerate", str(args.fps),
                    "-i", str(FRAMES / "f%05d.png"), "-filter_complex",
                    "split[a][b];[a]palettegen=max_colors=256:stats_mode=full[p];[b][p]paletteuse=dither=sierra2_4a",
                    "-loop", "0", str(gif)], check=True)

    # Animated WebP with Pillow, as Beryl's (ffmpeg's libwebp_anim left rectangles): every frame a key frame.
    webp = OUT.with_suffix(".webp")
    images = [Image.open(f).convert("RGB") for f in frames]
    images[0].save(webp, save_all=True, append_images=images[1:], duration=round(1000 / args.fps), loop=0,
                   quality=88, method=4, kmin=1, kmax=1)

    receipt = {"page": str(PAGE.relative_to(ROOT)), "query": query, "fps": args.fps, "frames": len(frames),
               "duration_s": round(timing["duration"], 3),
               "outputs": {str(p.relative_to(ROOT)): p.stat().st_size for p in (gif, webp)}}
    OUT.with_suffix(".json").write_text(json.dumps(receipt, indent=2) + "\n")
    print(json.dumps(receipt, indent=2))


if __name__ == "__main__":
    main()
