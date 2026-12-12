#!/usr/bin/env python3
"""Cut the listing's game clips from PK's recordings (WebP for Nexus, GIF for CurseForge) and its stills from captures.

PK, 2026-12-11: the listing shows real game clips, not made-up animations ("ill make gif in game"). Every clip is
described in tools/game_clips.json: the recording, where it starts, how long, the crop (width, height, left, top in
the recording's pixels) and the output size. A crop is chosen once with PK, kept symmetric around what matters, with
no MangoHud; the picture is never retouched. The recordings stay on PK's machine (sourceDir), never in git.

The GIF is smaller and slower than the WebP ("gif" in the clip: width, fps), with an ordered dither: at the WebP's
size and an error-diffusion dither the first clip weighed 22 MB, at 640 px, 12 fps and bayer 6.5 MB, panel readable.

Renders at nice 19 on cores 1-3. Frames go to .local/game-clips/<name> (not kept in git). Needs ffmpeg and Pillow.

Stills ("stills" in the same file) are game window captures taken on PK's signal (`import -window` on the window
"Pal", lossless, kept in .local), cropped the same way and saved as PNG, nothing else changed.

Usage: python3 tools/game_clips.py [name ...]   (no name: every clip and still)
"""
import argparse
import json
import shutil
import subprocess
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SPEC = ROOT / "tools/game_clips.json"
FRAMES = ROOT / ".local/game-clips"


def run(*command):
    subprocess.run(["nice", "-n", "19", "taskset", "-c", "1-3", *command], check=True)


def cut(clip, source_dir, out_dir):
    source = source_dir / clip["source"]
    if not source.is_file():
        raise SystemExit(f"{clip['name']}: the recording {clip['source']} is not in {source_dir}")
    frames = FRAMES / clip["name"]
    shutil.rmtree(frames, ignore_errors=True)
    frames.mkdir(parents=True)
    w, h, left, top = clip["crop"]
    run("ffmpeg", "-loglevel", "error", "-threads", "3", "-ss", str(clip["start"]), "-t", str(clip["length"]),
        "-i", str(source), "-vf", f"crop={w}:{h}:{left}:{top},fps={clip['fps']},scale={clip['width']}:-2:flags=lanczos",
        str(frames / "f%05d.png"))
    pictures = sorted(frames.glob("f*.png"))

    out = out_dir / clip["name"]
    gif, light = out.with_suffix(".gif"), clip["gif"]
    run("ffmpeg", "-y", "-loglevel", "error", "-threads", "3", "-framerate", str(clip["fps"]),
        "-i", str(frames / "f%05d.png"), "-filter_complex",
        f"fps={light['fps']},scale={light['width']}:-2:flags=lanczos,split[a][b];"
        "[a]palettegen=max_colors=256:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle",
        "-loop", "0", str(gif))
    # Animated WebP with Pillow, every frame a key frame (ffmpeg's libwebp_anim left rectangles in Beryl's).
    webp = out.with_suffix(".webp")
    images = [Image.open(p).convert("RGB") for p in pictures]
    images[0].save(webp, save_all=True, append_images=images[1:], duration=round(1000 / clip["fps"]), loop=0,
                   quality=75, method=4, kmin=1, kmax=1)
    receipt = {**{k: clip[k] for k in ("source", "start", "length", "crop", "fps", "width", "gif")},
               "frames": len(pictures), "size": list(images[0].size),
               "outputs": {str(p.relative_to(ROOT)): p.stat().st_size for p in (gif, webp)}}
    out.with_suffix(".json").write_text(json.dumps(receipt, indent=2) + "\n")
    return receipt


def still(item, out_dir):
    source = ROOT / item["source"]
    if not source.is_file():
        raise SystemExit(f"{item['name']}: the capture {item['source']} is missing")
    w, h, left, top = item["crop"]
    picture = Image.open(source).convert("RGB")
    if left + w > picture.width or top + h > picture.height:
        raise SystemExit(f"{item['name']}: crop {item['crop']} leaves the {picture.size} capture")
    out = (out_dir / item["name"]).with_suffix(".png")
    picture.crop((left, top, left + w, top + h)).save(out, optimize=True)
    return {"source": Path(item["source"]).name, "crop": item["crop"], "output": str(out.relative_to(ROOT)),
            "bytes": out.stat().st_size}


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("names", nargs="*")
    args = parser.parse_args()
    spec = json.loads(SPEC.read_text())
    clips = [c for c in spec["clips"] if not args.names or c["name"] in args.names]
    stills = [s for s in spec.get("stills", []) if not args.names or s["name"] in args.names]
    unknown = set(args.names) - {c["name"] for c in clips + stills}
    if unknown:
        raise SystemExit(f"no such clip in {SPEC.name}: {', '.join(sorted(unknown))}")
    for item in stills:
        print(json.dumps({item["name"]: still(item, ROOT / spec["out"])}))
    for clip in clips:
        print(json.dumps({clip["name"]: cut(clip, Path(spec["sourceDir"]).expanduser(), ROOT / spec["out"])}, indent=2))


if __name__ == "__main__":
    main()
