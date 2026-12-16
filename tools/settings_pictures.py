#!/usr/bin/env python3
"""The pictures of the Mod Settings tab: two per section, each 350 x 220, cut from real game footage.

PK, 2026-12-12: "make both gif the same sizing ... Sizing also for the monitoring stand". Each picture is a crop of the
same 1.59 shape scaled to SIZE; a clip writes its first shown frame as a JPEG still and all its frames as one H.264 video,
10 a second, that the game's own media player shows over the still (src/mods_settings.lua). Needs ffmpeg with libx264.
Sources:
  - the glow: the public upgrade animation (assets/showcase/growing-grounds-upgrade-web.gif), frames 96 to 164, one in two
  - the game: PK's recording ~/Videos/Screencasts/Screencast_20261211_173318.webm, 2.8 s to 6.8 s, 10 a second
  - the stand: PK's two captures of 2026-12-11 (.local/stand-shots-20261211/, not in git), the panel and the Pal list
  - Base looks (PK, 2026-12-16: "some visual would be nice to have in the settings"): a test copy's base in pink under
    its glyph (.local/colorful-base-20261212/probe/shots/size-base.png) and the research trees in their works' colours
    (.local/lab-colours-in-gg-20261215.png)
  - Worlds you host: the colour card of the page (assets/showcase/glance/base-look-card.jpg) and the docked spheres'
    close-up from the page's clip (assets/showcase/refresh/growing-grounds-dock-spheres.webp, frames 47 to 106)
  - Monitoring Stand defaults: PK's stand screen of 2026-12-15 (.local/eat-fill-20261215/pk-stand-screen-20261215.webp)
  - Base care: Palished's bed count card (../Palished/assets/showcase/card-bed-count.png), the work moved here from it
Writes into assets/; prints what it wrote. Names given on the command line (stand, glow, game, looks, world,
defaults, care) cut only those; none cuts them all.
"""
import glob
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SIZE = (350, 220)
RECORDING = Path.home() / "Videos/Screencasts/Screencast_20261211_173318.webm"
# .local is git-ignored: it lives in the main checkout, not in a worktree of it
LOCAL = Path(os.environ.get("GG_LOCAL", ROOT / ".local"))
SHOTS = LOCAL / "stand-shots-20261211"


def fit(im, box):
    x, y, w, h = box
    assert abs(w / h - SIZE[0] / SIZE[1]) < 0.01, f"crop {box} is not the pictures' shape"
    return im.convert("RGB").crop((x, y, x + w, y + h)).resize(SIZE, Image.LANCZOS)


def save(im, rel, quality):
    """JPEG, not PNG: these are photographs of the game, a third of the size (the game reads a file by its content)."""
    path = ROOT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path, quality=quality, optimize=True)
    return rel


def clip(name, frames, still):
    """The still (frame `still`, counted from 1) as a JPEG, and the frames as an MP4 the engine plays: H.264 in 4:2:0,
    the moov at the front, no sound. The video starts on the still and loops, so taking the still's place shows no jump.
    The game under Proton plays MP4 and refuses WebM (Palished, 2026-12-15)."""
    frames = frames[still - 1:] + frames[:still - 1]
    # the frames of 2026-12-11, the PNG sheet of 2026-12-12, the JPEG sheet of 2026-12-13
    for old in [ROOT / "assets" / name, ROOT / "assets" / f"{name}.png", ROOT / "assets" / f"{name}-sheet.png",
                ROOT / "assets" / f"{name}-sheet.jpg"]:
        if old.is_dir():
            shutil.rmtree(old)
        elif old.exists():
            old.unlink()
    print(save(frames[0], f"assets/{name}.jpg", 90), f"frame {still}")
    with tempfile.TemporaryDirectory() as tmp:
        for i, im in enumerate(frames):
            im.save(os.path.join(tmp, f"{i:02d}.png"))
        video = ROOT / "assets" / f"{name}.mp4"
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-framerate", "10", "-i", os.path.join(tmp, "%02d.png"),
                        "-c:v", "libx264", "-preset", "slow", "-crf", "20", "-pix_fmt", "yuv420p", "-movflags", "+faststart",
                        "-an", str(video)], check=True)
    print(f"assets/{name}.mp4", f"{len(frames)} frames, {video.stat().st_size // 1024} KB")


def glow():
    gif = Image.open(ROOT / "assets/showcase/growing-grounds-upgrade-web.gif")
    frames = []
    for n in range(96, 165, 2):
        gif.seek(n)
        frames.append(fit(gif, (134, 69, 430, 270)))  # the 430 x 220 crop of 2026-12-11, taller to the shared shape
    clip("settings-upgrade", frames, still=12)  # GIF frame 118


def game():
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run(["ffmpeg", "-v", "error", "-ss", "2.8", "-i", str(RECORDING), "-t", "4", "-vf", "fps=10",
                        os.path.join(tmp, "%02d.png")], check=True)
        files = sorted(glob.glob(os.path.join(tmp, "*.png")))[:40]
        assert len(files) == 40, f"{len(files)} frames from the recording"
        # 1960 x 1038: the Base Upgrade screen and the badge; the party list (left) and Base Info (right) stay out
        frames = [fit(Image.open(f), (340, 110, 1209, 760)) for f in files]
    clip("settings-upgrade-game", frames, still=22)


def stand():
    # 1960 x 1014 window captures: the stand's screen (paces, this base's settings, work hours), the Pal list with its
    # group letters at the end of each row
    print(save(fit(Image.open(SHOTS / "stand-panel.png"), (525, 147, 925, 582)), "assets/settings-stand-panel.jpg", 90))
    print(save(fit(Image.open(SHOTS / "stand-pals.png"), (196, 147, 1029, 647)), "assets/settings-stand-pals.jpg", 90))


def looks():
    print(save(fit(Image.open(LOCAL / "colorful-base-20261212/probe/shots/size-base.png"), (300, 80, 1260, 792)),
               "assets/settings-base-look.jpg", 90))
    # 1020 x 930, the nine trees in three rows of three: the first two rows
    print(save(fit(Image.open(LOCAL / "lab-colours-in-gg-20261215.png"), (0, 0, 1020, 641)),
               "assets/settings-lab-colours.jpg", 90))


def world():
    # 410 x 550: the colours, each work's locked ones, and the glyphs' label
    print(save(fit(Image.open(ROOT / "assets/showcase/glance/base-look-card.jpg"), (0, 0, 410, 258)),
               "assets/settings-colour-card.jpg", 90))
    webp = Image.open(ROOT / "assets/showcase/refresh/growing-grounds-dock-spheres.webp")
    frames = []
    for k in range(40):  # the close-up, 15 a second, taken at 10 a second
        webp.seek(47 + round(k * 1.5))
        frames.append(fit(webp, (47, 0, 805, 506)))
    clip("settings-dock", frames, still=1)


def defaults():
    # 1071 x 885: this base's column, its four values and the work hours' first row
    print(save(fit(Image.open(LOCAL / "eat-fill-20261215/pk-stand-screen-20261215.webp"), (548, 152, 464, 292)),
               "assets/settings-stand-defaults.jpg", 90))


def care():
    print(save(fit(Image.open(ROOT.parent.parent / "Palished/assets/showcase/card-bed-count.png"), (67, 0, 1145, 720)),
               "assets/settings-bed-count.jpg", 90))


if __name__ == "__main__":
    parts = {"stand": stand, "glow": glow, "game": game, "looks": looks, "world": world, "defaults": defaults, "care": care}
    for name in sys.argv[1:] or list(parts):
        parts[name]()
