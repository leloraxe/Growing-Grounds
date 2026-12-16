#!/bin/sh
# Makes the small copies of the glyph pictures that the base colour card shows (assets/glyphs/card/<id>.png, 128 x 128).
# The world glyph keeps the 512 px originals in assets/glyphs/. Run from anywhere: it works on the repository it sits in.
# Needs ImageMagick (magick or convert), Python with Pillow and numpy. Re-run it after a glyph picture changes.
set -e
root=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$root/assets/glyphs/card"
if command -v magick >/dev/null 2>&1; then im="magick"; else im="convert"; fi
for src in "$root"/assets/glyphs/*.png; do
    name=$(basename "$src")
    "$im" "$src" -filter Lanczos -resize 128x128 -strip -define png:color-type=6 "$root/assets/glyphs/card/$name"
done
# Then the cards become palette PNGs, as the world glyphs are (tools/glyph_palette.py).
python3 "$root/tools/glyph_palette.py" "$root/assets/glyphs/card"
