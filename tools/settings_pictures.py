#!/usr/bin/env python3
"""The pictures of the Mod Settings tab: two per section, each 350 x 220, cut from real game footage.

PK, 2026-12-12: "make both gif the same sizing ... Sizing also for the monitoring stand". Each picture is a crop of the
same 1.59 shape scaled to SIZE; a clip writes its still and its numbered frames. Sources:
  - the glow: the public upgrade animation (assets/showcase/growing-grounds-upgrade-web.gif), frames 96 to 164, one in two
  - the game: PK's recording ~/Videos/Screencasts/Screencast_20261211_173318.webm, 2.8 s to 6.8 s, 10 a second
  - the stand: PK's two captures of 2026-12-11 (.local/stand-shots-20261211/, not in git), the panel and the Pal list
Writes into assets/; prints what it wrote.
"""
import glob
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SIZE = (350, 220)
RECORDING = Path.home() / "Videos/Screencasts/Screencast_20261211_173318.webm"
SHOTS = ROOT / ".local/stand-shots-20261211"


def fit(im, box):
    x, y, w, h = box
    assert abs(w / h - SIZE[0] / SIZE[1]) < 0.01, f"crop {box} is not the pictures' shape"
    return im.convert("RGB").crop((x, y, x + w, y + h)).resize(SIZE, Image.LANCZOS)


def save(im, rel):
    path = ROOT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path, optimize=True)
    return rel


def clip(name, frames, still):
    """frames: the list of images; still: the frame number (1-based) shown until the frames are in."""
    folder = ROOT / "assets" / name
    if folder.exists():
        shutil.rmtree(folder)
    for i, im in enumerate(frames, 1):
        save(im, f"assets/{name}/{i:02d}.png")
    save(frames[still - 1], f"assets/{name}.png")
    print(f"assets/{name}.png and {len(frames)} frames, still = frame {still}")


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
    print(save(fit(Image.open(SHOTS / "stand-panel.png"), (525, 147, 925, 582)), "assets/settings-stand-panel.png"))
    print(save(fit(Image.open(SHOTS / "stand-pals.png"), (196, 147, 1029, 647)), "assets/settings-stand-pals.png"))


if __name__ == "__main__":
    stand()
    glow()
    game()
