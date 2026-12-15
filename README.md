# Growing Grounds

![Growing Grounds, the ultimate base upgrade mod: eight tiles light up in turn, one per feature, from base range to the base glyph.](assets/showcase/banner/growing-grounds-banner-glance.webp)

**Your base grows with every upgrade: more room, more storage, tougher walls, and a look all your own.**

## At a glance

- **Bigger bases:** your base's range grows with every upgrade, up to twice as wide.
- **Roomier chests:** up to 25 extra slots in chests and food boxes.
- **More Palbox boxes:** from 32 boxes up to 64.
- **Torches that last:** torches in your base burn up to 4.5 times longer.
- **Walls that hold:** what you build in your base gets up to 4.5 times its HP.
- **Pals that learn on the job:** base Pals earn up to +150% EXP.
- **A Monitoring Stand with rules:** break hours, break groups, rest on low SAN, and which wild Pals to fight.
- **Base colours:** research 17 colours in the lab (3 more are free), then paint your Palbox and border.
- **A sphere in the dock:** throw a Pal Sphere at your Palbox and it stays in the dock.
- **Base glyphs:** a sign over your Palbox, earned by deeds, seen from far away.
- **A lab in colour:** each research tree, its levels, nodes and background in the colour of its work.
- **An upgrade you can see:** a wave crosses your base and its border steps out.

Every feature can be turned off: **World Settings** or **config.lua** for your world, and Settings, **Mod Settings**, **Growing Grounds** for what you see.

## Bigger bases

Each base upgrade widens your base's range by 4%, up to twice as wide. The game's own upgrade screen shows what the next level brings.

![In game: the Base Level 24 screen lists the next bonuses (range, chest slots, Palbox boxes, torch time, structure HP, Pal EXP), the base is upgraded, and Base Level 25 appears over the base.](assets/showcase/refresh/growing-grounds-base-upgrade.webp)

## Roomier chests

From base level 11, every chest, Feed Box and Cold Food Box in your base gets one more slot per level, up to 25 extra. A slot in use is never taken away.

![In game: an empty Metal Chest in a level 19 base, 24 slots and 10 more, with "+10 slots" in its title bar.](assets/showcase/growing-grounds-chest-empty.png)

## More Palbox boxes

Your Palbox starts at 32 boxes and gains boxes with your base's level, up to 64. Boxes with Pals in them are kept.

![In game: the Palbox open on Box 50, past the game's 32 boxes, with the base's Pals below.](assets/showcase/growing-grounds-beta-palbox.png)

## Torches that last

From base level 6, torches in your base burn a little longer at every upgrade, up to 4.5 times as long.

![In game: the Base Level Reward list, with Torch Burn Time going up at the next level.](assets/showcase/growing-grounds-torch-rewards.png)

## Walls that hold

From base level 6, everything you build in your base gets more HP at every upgrade, up to 4.5 times. A damaged piece keeps its share of HP.

## Pals that learn on the job

From base level 11, the Pals working at your base earn more EXP, up to +150%. Only base Pals: never you, never your party.

![In game: the Base Level Reward list at level 24: Base Pal EXP, range, chest slots, Palbox boxes, torch time and structure health, each with its next value.](assets/showcase/growing-grounds-grid-24.png)

## A Monitoring Stand with rules

At the Monitoring Stand, give your base break hours and split your Pals into break groups, so the work never stops all at once. From the High Quality stand, Pals with low SAN take a rest. You also choose which wild Pals your base fights; raids are always fought.

![In game: the Monitoring Stand with the base's rules beside the work paces: wild Pal level to fight from, Lucky Pals, rest below SAN, and the work hours of group A with a break at 12 and 13, while the base list shows Pals on a short break.](assets/showcase/refresh/growing-grounds-stand-panel.png)

![In game: the Monitoring Stand's list of base Pals, each with its break group letter at the end of its row.](assets/showcase/refresh/growing-grounds-stand-pals.png)

## Base colours

Research one of 17 colours at the end of a lab tree; it takes a Pal with work level 8 in that tree's work. Then open Base Upgrade at your Palbox: a card beside it paints the Palbox and your base's border, for every player to see. The game's teal and two more colours, Plum and Rose, are free from the start.

![In game: the card beside the base menu: the colour swatches, colours not yet researched greyed with a lock, then the glyph grid and the glyph's size, height, brightness and Faces you.](assets/showcase/glance/base-look-card.jpg)

## A sphere in the dock

Throw a Pal Sphere at your own Palbox and it takes the place of the sphere in the dock, for every player to see. The sphere is used up. Pick the docking effect you like in Mod Settings.

![In game: a Pal sphere is thrown at the Palbox and docks with a burst, then a close-up of the dock as green, yellow and red spheres click in.](assets/showcase/refresh/growing-grounds-dock-spheres.webp)

## Base glyphs

A glowing sign hangs over your Palbox in your base's colour, so you know where your base is from far away. 38 glyphs: the camp, star, leaf, heart and bolt are free; your guild earns the rest by deeds: the guild knot comes with a second member or a second base, each tower boss you beat gives its crest, each solo arena rank its own, and 18 more come from a raid boss beaten, a cave found, a chained alpha, an egg on your Breeding Farm and other firsts. At your Palbox, pick the glyph, its size (10 to 30 m), its height (10 to 80 m), its brightness, its opacity (20 to 100 %, 60 % by default), and whether it faces you or turns slowly; every player sees it. Up close it fades, so it never blocks your view.

![In game: from far away, a yellow glyph marks the base over the trees; the view flies in and stops with the whole glyph in frame.](assets/showcase/glance/glyph-fly.webp)

## An upgrade you can see

When your base levels up, a wave of light runs over the ground from the Palbox to the edge, the border steps out to its new size, and a glow rises. Placing a Palbox sends one pulse to its edge too. Each player can turn these effects off in Mod Settings.

## Your world, your rules

Every number above is a default. Change it in World Settings, even the base level each bonus starts at, or in config.lua on a dedicated server. Colours and glyphs have their own World Settings rows. What only you see, like the stand panel and the effects, is in Settings, Mod Settings, Growing Grounds.

![The game's World Settings list with Growing Grounds' rows: range bonus per base upgrade, maximum range bonus, bonus chest slots, Palbox boxes, then more rows fading out.](assets/showcase/refresh/growing-grounds-settings-list.png)

## Install or update

Requires a compatible **UE4SS loader for Palworld**, installed separately.
The loader must provide `ExecuteInGameThreadWithDelay` and
`LoopInGameThreadWithDelay` (available in **UE4SS Palworld 4.0.0**, Okaetsu/RE-UE4SS, the loader
tested with Palworld 1.1; the earlier fork 2281fa31 has them too).
Install Growing Grounds on the **host/server and clients**; update both sides
together.

1. Save and close the game/server, and keep a world backup.
2. Copy the `BaseRangeGrowth` folder into your existing UE4SS `Mods` folder.
   A manual loader normally uses `Pal/Binaries/Win64/ue4ss/Mods/`.
   An existing Workshop loader uses `Mods/NativeMods/UE4SS/Mods/`.
3. Preserve your `config.lua` preferences, any `world-settings.ini` / `.bak`
   files and the server's `stand-state.txt` when updating. Add new options from the supplied default config as needed.
4. Restart the server and clients. Allow up to five seconds for the initial row.

**Older configurations:** `maxRangePercent=200` is read as a **+100% bonus**,
with the previous cap preserved. New configurations use `maxRangeBonusPercent=100`.
Existing worlds keep their effective limit; saving World Settings converts the
old key automatically. Choose a higher cap explicitly if you want more room.
Existing `growthPercentPerLevel` values are used again, independently of the
cap, within 0–20%. `0` keeps range growth off; a missing value defaults to 4%.

See [INSTALL.txt](INSTALL.txt) for configuration and removal.
Use your existing loader installation; the mod does not bundle UE4SS or require
PalSchema. Steam Workshop deployment of this mod remains unverified.

## What changes in 0.2.6-beta

- **Base colours.** 17 new researches in the lab, each at the end of a work tree:
  Red, Orange, Amber, Yellow, Lime, Green, Mint, Sky, Ice, Blue, Indigo, Violet,
  Purple, Magenta, Pink, White and Prism (a rainbow). Once your guild has finished
  one, any of its bases can wear it: the Palbox glow and screen and the line of the
  base's boundary. A card sits just left of the base menu: click a colour swatch to
  paint the base. A colour your guild has not researched is greyed with a lock, and
  clicking it tells you which research it is. The server keeps each base's colour
  (`base-look.txt`) and every player sees it; the game's teal is the default and
  always free. `baseColors=false` adds no research and leaves the lab and the teal
  alone.
- **A grind on purpose.** Each colour needs a Pal with work level 8 (not its Pal
  level) in its tree's work, and costs the work of that tree's dearest research, two
  themed materials and Ancient Civilization items. The costs are a first guess and
  may change. The lab draws only Lv.1 to Lv.7, so Growing Grounds adds an Lv.8 label
  under Lv.7 where the colours sit: primary colour under Lv.7, second colour in the
  next column, the right side free on purpose. With "Research lab in each work's colour"
  on (the default), that Lv.8 band takes the colour of its tree like the other seven.
- **Base glyphs.** A sign glows over your Palbox in your base's colour, so you can
  find your base from far away. 38 glyphs: the camp, star, leaf, heart and bolt are
  free, the others earned by your guild's deeds: the guild knot comes when a second
  player joins your guild or it has a second base, each tower boss you beat gives its crest, each solo arena
  rank gives its own, and 18 more each have a deed of their own (the card names it),
  such as entering the Arena, beating a raid boss or a chained alpha, finding a cave,
  an egg on a Breeding Farm or wheat grown at a base. Pick one in the
  same card, with its look: size (10 to 30 m, 16 by default), height (10 to 80 m, 35
  by default), brightness (20 to 120 %) and Faces you (Off: it turns slowly). The
  look belongs to the base, so every player sees it. Up close the glyph fades to a
  quarter, so it never fills your screen. The server keeps each base's glyph and look
  in `base-glyph.txt` (never in your save). World Settings has a "Base glyphs" row
  (glyphs need the colours); your own "Show base glyphs" in Mod Settings hides them
  on your screen only.
- **A lab in colour.** Each research tree takes the colour of its work: its Lv.1 to Lv.8
  bands (the icons a little brighter at each level), lines, header, texts, nodes, scrollbar
  and background, a grid of the work's icons that drifts slowly and follows the scroll,
  the empty strip under the last band taken out of the scroll, and the "Research in progress"
  bar in the colour of what is being researched, with a badge of its icon and level. Two rows in Mod Settings > Growing Grounds > Base looks,
  both on by default: "Research lab in each work's colour" and "Research lab background in
  motion"; they follow at the next time you open the lab, and off gives the game's gold back.
  They change what you see on your own screen only.
- **Dock spheres.** Throw a Pal sphere at your own Palbox and it takes the place of
  the sphere in the dock, for every player to see. The sphere is used up. The same
  kind again flies on as in the game. Any member of the base's guild can do it. The
  server keeps the choice in `dock-sphere.txt` (never in your save).
  `dockSpheres=false` keeps the game's own dock sphere.
- **Sphere docking effect.** A new row in your own Settings, Mod Settings, Growing
  Grounds tab: the effect of a finished catch (default), the catch sparkles, golden
  sparkles, or none. It changes only what you see. In config.lua it is `dockEffect`
  (`'catch'`, `'close'`, `'sparkles'`, `'off'`); a config.lua without the line reads
  as `'catch'`.
- **The Mod Settings tab loads gently.** Four pictures of one size; nothing is loaded
  while the Settings window opens, the pictures come in one at a time once the tab is
  on screen, and each clip is one sheet moved frame by frame. This was made to remove
  the lag spike on opening.
- **Lighter.** The download is about 3 MB instead of 9 MB, and the mod does less
  work while you play: the colours, glyphs and dock spheres share one look at the
  Palboxes a second, there are fewer timers, and a dedicated server skips everything
  that only draws. No FPS benchmark is claimed.
- **Texts.** The new rows have texts in all 17 languages of the game; they are
  machine translations and have not been checked.

**Update the server and every client together.** Keep `config.lua`,
`world-settings.ini` / `.bak`, `stand-state.txt` and the new `base-look.txt`,
`base-glyph.txt` and `dock-sphere.txt`. A config.lua from 0.2.5 has no `baseColors`,
`baseGlyphs`, `dockSpheres`, `dockEffect`, `showBaseColors` or `showBaseGlyphs` line:
colours, glyphs and dock spheres are on and shown, and the effect is `'catch'`. A config.lua
from 0.2.6 has no `researchColors` or `researchParallax` line: both are on. A
0.2.5-beta client on a 0.2.6-beta server, and a client without the mod, have not been
tried.

See [release notes](publishing/release-0.2.6-beta.txt). Historical notes remain in
[publishing/](publishing/).

## Testing and current limits

Tested with Palworld **v1.1.0.106683** (client build 27199634, server 27199143) and
UE4SS Palworld **4.0.0** (Okaetsu/RE-UE4SS, 30afe5ff), and before it with Palworld
v1.0.5.102999 and the UE4SS Palworld fork 2281fa31, using
the Windows game and server executables through Proton/Wine, on a dedicated server
with one client, in English.

For 0.2.6, seen in game on 12 December 2026 in a solo test copy of the author's
world: the colour rows in the lab, the picker beside the base menu, a click painting
the Palbox and the boundary, the choice kept over a restart, the way back to teal, the
note on a colour not researched; the new layout in all nine trees; the Lv.8 label; the
"Sphere docking effect" row; throws of six kinds of sphere docking with a click and
the catch effect, the same kind refused, and the docked sphere kept over a restart. On
a copy of a dedicated server with no player joined: the colour rows in the lab before
the world loads, two finished colours kept through a save and a restart, a dock
sphere written into dock-sphere.txt shown on the Palbox after a restart (no throw,
since no player joined), and every colour on a work-level-8 band.

On 13 December 2026, on the author's own dedicated server with the author's client:
glyphs picked on two bases, and their size, height, brightness and Faces you changed,
each change one request that the server applied at once, each base keeping its own
look; the glyphs seen from far away over the base; no error in either log. In the solo
test copy: the same glyph solid from 90 m, fading at 45 m and faint at 22 m, and a
flight from 250 m to the glyph.

Removing the mod (tried in a test copy): a colour still in progress is dropped (the
world loads, the lab shows no research in progress); a finished one is lost at the
next save without the mod (see INSTALL.txt).

Not seen yet: a Pal actually doing a colour research (the finishes were forced for the
test); a colour click, a throw and the Lv.8 label over the network (glyphs and their
looks were); a second player and the guild knot; the new height steps above 45 m in
the author's own game; the lab in each work's colour as it is in this mod (the same code was seen in game
on 12 to 15 December 2026: the colours, the icons, the grid and the research bar; not the Lv.8
band painted in the same step as its label, nor the two switches turned off while the lab is open); the Ultimate, Exotic
and Ancient spheres in the dock; the base colour on the level-up glow; a client without
the mod, or a 0.2.5-beta client, on a 0.2.6-beta server; a controller; the texts in the
16 other languages. The docking effect also plays when a dock goes back to the game's
own sphere; that is not decided yet.

0.2.5 was seen in game for the stand's group column and panel, a Guild Chest at +14
slots at base level 24, and break hours on a test copy; its notes in
[publishing/](publishing/) say what was and was not seen.

Earlier versions were seen in game for range replication, the reward screen,
chest and feeding-box growth with occupied slots kept across a restart, Palbox
growth and shrinking, torch burn time, base Pal EXP and structure HP; each
version's notes in [publishing/](publishing/) say what was seen.

### Known limits

This is a beta. These still need broader in-game verification:

- larger guilds with multiple simultaneous clients;
- other Palbox capacity mods or range mods installed alongside;
- placement rejection near another base;
- Pal work and resource access throughout the expanded area;
- carriers filling the extra slots of chests and feeding boxes;
- the full reset and removal lifecycle;
- Palbox starts below 32 across a save and reload;
- native Windows, long sessions and other hardware.

The stand's group column works with the mouse only; a controller cannot reach it yet.
The stand panel has not been tried with a controller.

The mod's texts follow the game's language, in the 17 languages Palworld
ships. They were written with the game's own vocabulary but not reviewed by
native speakers: corrections are welcome. The celebration can start late after
closing the Palbox; the gameplay radius is already updated.

The server owns gameplay radius. Animation changes the visible boundary only.
Existing bases are not moved or deleted. Overlapping original base circles do
not receive extra growth; other nearby bases may reach a lower cap.

## Configuration

Gameplay options: `growthPercentPerLevel`, `maxRangeBonusPercent`, `maxChestBonusSlots`,
`chestStartLevel`, `startingPalboxBoxes`, `maxPalboxBoxes`, `palboxStartLevel`,
`maxTorchBonusPercent`, `torchStartLevel`, `maxPalExpBonusPercent`, `palExpStartLevel`,
`maxStructureHealthBonusPercent`, `structureStartLevel`, `resetToVanilla`.
Monitoring Stand (server): `standMinFightLevel`, `standIgnoreLuckyPals`, `standBreakHours`,
`standRestSanity`, `standGroupBreakHours`.
Base look: `baseColors`, `dockSpheres`, `dockEffect` (your own display choice).
Visual options: `upgradeAnimation`, `upgradeWave`, `upgradeRibbon`,
`upgradeEffectHeight` (centimetres), `placementPulse`.

There are no mod keyboard shortcuts or hot reload. An old `debug=true` setting
is ignored. Animations start automatically after a qualifying base upgrade.

## Share your experience

We'd love to see how Growing Grounds fits into your world! Leave a comment,
share a clip, or report a bug on
[Nexus Mods](https://www.nexusmods.com/palworld/mods/6047?tab=posts),
[CurseForge](https://www.curseforge.com/palworld/lua-code-mods/growing-grounds) or
[GitHub](https://github.com/leloraxe/Growing-Grounds/issues) so we can investigate and improve it. Game/UE4SS versions, your host/client setup
and steps to reproduce a problem are especially helpful. Please remove personal
information from logs before sharing them.

## Development

Run the Lua checks from this directory:

```sh
lua tests/test_palbox.lua ./
lua tests/test_main.lua ./
lua tests/test_changes.lua ./
lua tests/test_range.lua ./
lua tests/test_settings.lua ./
lua tests/test_storage.lua ./
lua tests/test_chest_ui.lua ./
lua tests/test_objects.lua ./
lua tests/test_preview.lua ./
lua tests/test_ui.lua ./
lua tests/test_wave.lua ./
lua tests/test_motion.lua ./
lua tests/test_texts.lua ./
lua tests/test_torch.lua ./
lua tests/test_stand.lua ./
lua tests/test_stand_ui.lua ./
lua tests/test_pal_exp.lua ./
lua tests/test_structure_health.lua ./
lua tests/test_reward_flow.lua ./
lua tests/test_colors.lua ./
lua tests/test_dock_sphere.lua ./
lua tests/test_lab_band.lua ./
lua tests/test_mods_settings.lua ./
python3 tests/test_release.py
python3 tools/release.py
```

Release archives use an explicit runtime allowlist. Research exports, private
sidecars, logs and loader binaries are excluded. The internal folder/mod ID stays
`BaseRangeGrowth`. [Workshop notes](publishing/WORKSHOP.txt) describe the unverified
Workshop packaging route.

## Credits and permissions

Built with OpenAI Codex and Claude under LeLorax's direction, including code,
documentation and the original icon/glow assets. The author chose the behavior,
tested it in game and supplies real gameplay media. No generated gameplay
imagery or third-party game files are bundled.

Growing Grounds is unofficial. Palworld and its game assets belong to their
respective owners. Follow [Pocketpair's mod guidelines](https://guideline.palworldgame.com/palworld-mod-guideline).

All rights reserved. Downloading and using the mod is allowed. Redistribution,
published modifications and reuse require permission; see [LICENSE.txt](LICENSE.txt).
