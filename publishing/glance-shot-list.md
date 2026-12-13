# Growing Grounds page, Palished's layout — shot list (draft, 13 Dec 2026)

PK, 13 Dec 2026: "i like how palished has all the feature lay out like that, id like something similar with GG's, and
the gif after wards explaining the feature or pictures".

The page now follows Palished's Nexus page: banner, one centred line, **At a glance** (one bold name and one line per
feature), where to turn features off, then one section per feature with its picture or clip, then Getting started,
Share your experience and the credit line. Nothing here is published, pushed or uploaded.

- Source: `publishing/refresh/content.json` (keys `accent`, `intro_center`, `glance`, and `title` / `text` / `media` per
  section), rendered by `python3 tools/showcase_listings.py --sync-readme`.
- Outputs: `publishing/refresh/description.bbcode` (Nexus), `.md` (CurseForge), `.html`, `.txt`, `preview.html` (open it
  in a browser to read the whole page), and the top of `README.md` down to "Install or update".
- `publishing/description.*` (the copy of what is online) is untouched: it is replaced only at publish time.

## Banner

| What | File | State |
|---|---|---|
| Still, 1920 × 1080, 8 tiles | `assets/showcase/banner/growing-grounds-banner-glance.png` | drawn (0.8 MB) |
| Animated, each tile in turn, name under it, 10 s loop | `assets/showcase/banner/growing-grounds-banner-glance.webp` | 5.7 MB, every frame a key frame (the 2.0 MB one broke the backdrop into blocks on Nexus) |
| GIF for CurseForge | `assets/showcase/banner/growing-grounds-banner-glance.gif` | 9.2 MB |
| Spec | `tools/banner/banner-glance.json` | the live banner's values (f63de84) + 2 tiles |

- Same title, tagline ("The ultimate base upgrade mod") and backdrop as the live banner; six bonus tiles, then Base
  colours (a painter's palette whose dabs take Red, Yellow, Sky, Violet) and Base glyphs (diamond with the camp castle,
  one slow turn), at the live banner's 152 px. PK, 13 Dec.: the stand's cup, the sphere and the wave tiles removed,
  "so we only keep the color and the Glyph at the end"; the palette redrawn (its thumb hole ran into the notch: a
  bitten cookie), notch and holes cut out so the see-through tile shows through them.
- WebP: Pillow, every frame a key frame. ffmpeg's libwebp_anim drew each frame over the last and left 8 px squares that
  barely changed, so the panning backdrop broke into blocks (PK's screenshot of Nexus, 13 Dec.); a key frame every 6
  frames still showed steps on the cliff.
- This banner sits in the page body, where Nexus writes nothing over it. The Nexus **header** (the 1300 × 372 strip that
  Nexus covers and crops on phones) is a different image; it stays as it is, without text.
- Render: `python3 tools/banner/render_banner.py --spec tools/banner/banner-glance.json` (`--still`, `--icons`).

## One picture or clip per feature

All pictures are from the real game, cropped only (same amount off each side), never retouched. "Reused" means
already in git; "new crop" means cut from a test-copy capture of 12–13 Dec.

| Feature | Picture or clip | File | State |
|---|---|---|---|
| Bigger bases | clip: Base Level 24 screen, upgrade, Level 25 over the base (PK's screencast, 11 Dec) | `assets/showcase/refresh/growing-grounds-base-upgrade.webp` (+ `.gif`) | reused, on the 0.2.5 page |
| Roomier chests | still: empty Metal Chest at level 19, 24 + 10 slots, "+10 slots" in its bar (27 Nov) | `assets/showcase/growing-grounds-chest-empty.png` | reused |
| More Palbox boxes | still: Palbox open on Box 50 (15 Nov) | `assets/showcase/growing-grounds-beta-palbox.png` | reused |
| Torches that last | still: reward list, Torch Burn Time going up (28 Nov) | `assets/showcase/growing-grounds-torch-rewards.png` | reused; numbers are from the 0.2.4 rule |
| Walls that hold | — | — | **missing** (see below) |
| Pals that learn on the job | still: reward list at level 24, Base Pal EXP 48 % → 50 % (5 Dec) | `assets/showcase/growing-grounds-grid-24.png` | reused |
| Monitoring Stand | two stills: the panel, the Pal list with group letters (11 Dec) | `assets/showcase/refresh/growing-grounds-stand-panel.png`, `…-stand-pals.png` | reused, on the 0.2.5 page |
| Base colours | still: the colour card beside the base menu (swatches, locks, glyph grid, look sliders) | `assets/showcase/glance/base-look-card.jpg` (from `probe/shots/r2-card-after.png`) | **new crop** |
| A sphere in the dock | clip: walk, throw, dock, then green → yellow → red close-up (12 Dec, PK: "Keep it") | `assets/showcase/refresh/growing-grounds-dock-spheres.webp` (+ `.gif`) | reused |
| Base glyphs | clip: a flight from 250 m to the glyph, slowing evenly to a stop on the whole glyph, held 1 s; HUD removed (13 Dec, release code bdabb6c). The turning giant glyph was on the page for a morning; PK preferred the flight ("i think id prefer that"), it is at 70e3411 | `assets/showcase/glance/glyph-fly.webp` (+ `.gif`, `.json`) | **new** |
| An upgrade you can see | — | — | **missing** |
| Your world, your rules | still: World Settings list with GG's rows | `assets/showcase/refresh/growing-grounds-settings-list.png` | reused |

(`probe/` = `.local/colorful-base-20261212/probe/`.)

## Still to capture (none taken this session)

No new capture was taken here: PK's own game was running (Steam, from 02:16), then the GG feature session had the
test copy for the glyph fade (its fade photos are used above). Captures go through the test copy only (`probe/launch.sh`, `send.sh`, `shot.sh`), inputs only
to its cgroup-proven window (`sandbox-window.sh`).

1. ~~Base glyphs, the hook~~: done 13 Dec, `glyph-fly` (a scripted camera flight in the test copy, 250 m to 14 m, 8.7 s).
   Retaken without the HUD (PK: "use how beryl capture pictures, without the UI arround"), and `glyph-spin` added (PK: "A gif,
   of the giant glyph spinning over my base would be cool", "Front plan like you did"); it replaces the castle still.
   Recipe: `.local/colorful-base-20261212/probe/take.sh` then `gif/make-clips.sh`. Captures for the page: HUD off.
   Then PK, 13 Dec.: "i think id prefer that, you just need to stop earlier so it stop with the full glyph full plan":
   the flight alone, cut at 9.5 s (`make-clips.sh fly2`); the spin left the page.
   Then "slow down a bit the end so it doesnt stop too abrutly": the speed falls to zero over the last 2 s
   (`make-clips.sh fly3`).
2. **Upgrade wave**: a clean clip of a level-up, fixed camera, no frame counter: the wave over the ground, the border
   stepping out, the glow rising (also PK's wish of 10 Nov). Needs a base one level short of its next upgrade.
3. **Walls that hold**: the HP bar of a damaged wall. The 5 Dec capture (`.local/structure-hp-proof-20261205/`) shows
   the builder's in-game name and player ID right under the bar, so it is not used; any close-up of a structure shows
   that plate. PK to choose: show his in-game name, or use the reward row (Structure Health) instead.
4. **Base colours, in action** (nice to have): a click on a swatch and the Palbox and border turning that colour. Frame
   it so the Palbox's name plate and the interact prompt stay out (`probe/shots/red-palbox.png` has both).

## Not verified

- The fade up close: seen in the test copy by the GG feature session (the three fade photos, 13 Dec 02:47); its fix
  a9347ba is installed on PK's client and server. Not seen by this session in game.
- Every sentence was checked against `config.lua` and `src/` (bonus starts and caps, Palbox 32 → 64, occupied slots
  kept, stand rules, 17 colours and work level 8, dock rules, 16 glyphs and their deeds, Size 10–30 m, Height 10–80 m,
  35 m default, brightness 20–120 %, wave and pulse). Not re-tried in game for this page.
- "Every feature can be turned off": bonuses at 0 (Palbox: start = maximum), colours and glyphs by their World Settings
  rows, dock spheres in `config.lua` only, the stand's rules start at the game's values and its panel hides in Mod
  Settings, the effects in Mod Settings.
- Getting started still carries the 0.2.5 install text (it does not name `base-look.txt`, `dock-sphere.txt` or
  `base-glyph.txt`), and the README's "What changes in 0.2.6-beta" has no glyph entry: both belong to the 0.2.6
  release text.
- CurseForge's form of the new layout (its editor wants HTML in WYSIWYG mode) and the Nexus page at phone width are
  not checked. Image addresses are local; at publish they get pinned with `--asset-base`. `gallery.json` still names
  the live banner still.
