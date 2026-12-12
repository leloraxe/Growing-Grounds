# Growing Grounds

![Growing Grounds, the ultimate base upgrade mod: the six bonuses light up one by one over a Palworld clearing.](assets/showcase/banner/growing-grounds-banner.webp)

Your base grows with you. Every base upgrade makes it bigger, roomier and tougher, and the game's own upgrade screen shows what you get next.

### More room to build. Your base's range grows with every upgrade, up to twice as wide.

![In game: the Base Level 24 screen lists the next bonuses (range, chest slots, Palbox boxes, torch time, structure HP, Pal EXP), the base is upgraded, and Base Level 25 appears over the base.](assets/showcase/refresh/growing-grounds-base-upgrade.webp)

**More room for your stuff.** Chests get up to 25 extra slots. Feed Boxes and Cold Food Boxes too.

**More Palbox boxes.** Go from 32 boxes up to 64.

**Torches that last.** Torches in your base burn up to 4.5 times longer.

**Walls that hold.** What you build in your base gets up to 4.5 times its HP.

**Pals that learn on the job.** Pals working at your base earn up to +150% EXP.

**A base that takes breaks.** At the Monitoring Stand, give your base break hours and split your Pals into break groups, so the work never stops all at once. From the High Quality stand, Pals with low SAN take a rest. You also choose which wild Pals your base fights.

![In game: the Monitoring Stand with the base's rules beside the work paces: wild Pal level to fight from, Lucky Pals, rest below SAN, and the work hours of group A with a break at 12 and 13, while the base list shows Pals on a short break.](assets/showcase/refresh/growing-grounds-stand-panel.png)

![In game: the Monitoring Stand's list of base Pals, each with its break group letter at the end of its row.](assets/showcase/refresh/growing-grounds-stand-pals.png)

**Your world, your rules.** Those are the defaults. Change any of them in World Settings, even the base level each bonus starts at, or in config.lua on a dedicated server. Each player can also turn the level-up effects on or off in their own Settings, under Mod Settings.

![The game's World Settings list with Growing Grounds' rows: range bonus per base upgrade, maximum range bonus, bonus chest slots, Palbox boxes, then more rows fading out.](assets/showcase/refresh/growing-grounds-settings-list.png)

## Install or update

Requires a compatible **UE4SS loader for Palworld**, installed separately.
The loader must provide `ExecuteInGameThreadWithDelay` and
`LoopInGameThreadWithDelay` (available in the tested Palworld fork **2281fa31**).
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

## What changes in 0.2.5-beta

- **Bigger rewards, later.** Chests now gain up to 25 bonus slots and base Pals up
  to +150% EXP, both starting after base level 10: one slot and +6% per level from
  level 11. Two new settings, `chestStartLevel` and `palExpStartLevel` (1..34,
  default 10), choose where each starts; 1 gives the 0.2.4 rule. Any whole number
  of chest slots from 0 to 50 is accepted. In the reward grid, both cells sit side
  by side on the last row and stay hidden until the upgrade that gives the first
  slot or percent.
- **A start level for every bonus.** Torches, structure health and the Palbox get
  one too: nothing up to it, then an even climb to the cap at the last base level.
  Three new settings (1..34): `palboxStartLevel` (default 1, the Palbox schedule of
  0.2.4), `torchStartLevel` and `structureStartLevel` (default 5: with the default
  +350%, torches and structures begin at level 6, about +11.7% a level). A start
  level of 1 gives that bonus its 0.2.4 rule. The torch and structure health cells
  stay hidden until the upgrade that gives their first bonus, and so does the
  Palbox cell when its start level is above 1.
- **Break groups at the Monitoring Stand.** The stand's work menu gets a last
  column: click a Pal's letter to move it to the next group, A to C at the
  Monitoring Stand, A to D at the High Quality one, A to F at the Ancient one. Each
  group has its own break hours (`standGroupBreakHours`), so the base never stops
  all at once; during a break the group's Pals leave every job and idle, eat and
  rest on their own. The server keeps each Pal's group across restarts.
- **The stand looks after the base.** Base-wide break hours (`standBreakHours`);
  from the High Quality stand, a Pal under 30 SAN rests until it is back to 60
  (`standRestSanity`, 0 turns it off); wild Pals under `standMinFightLevel` and,
  if you choose, Lucky Pals (`standIgnoreLuckyPals`) are left alone. A raid is
  always fought. Each default keeps the game's own behaviour, apart from the SAN
  rest, which starts at 30, the game's own SAN warning.
- **A panel at every Monitoring Stand.** The stand's screen shows its four paces in
  two rows and, beside them, this base's settings: the wild Pal level it fights
  from (1..99), Lucky Pals fought or spared, the SAN rest (High Quality stand and
  up, 0..95) and the break hours of the whole base and of each group, a tick to
  work and an X for a break. Each base keeps its own values on the server
  (stand-state.txt); the config.lua values above are the defaults for every
  setting nobody has changed at that base. Only players allowed to manage the
  base's Pals can change them in the panel, and the server takes a change only
  from the base's own guild. A player without the mod sees the game's own stand,
  and the server still applies the base's settings.
- **Drawn with the game's screens.** The stand column, the reward grid and the
  chest's "+N slots" label appear in the same frame as the game's own menu, no
  longer a moment later.
- **Your own display choices, in the Settings window.** A new "Mod Settings" entry
  (left column of the game's Settings, under Controls; the author's other mods
  that have one share it) holds a Growing Grounds tab with six on/off rows: the stand's panel
  (off: the game's own stand screen on your game; the base's settings still apply
  on the server), the break feature (the work menu's group column and the
  panel's work hours; off hides both, the base's hours still apply), the upgrade
  celebration, its rising glow (off also turns the ground wave off), its ground
  wave, and the Palbox placement pulse. They change only what you see in your own
  game, never a rule of the server or of a base, and a dedicated server has no
  Settings window. Confirming in the game's own "apply?" question saves them in
  your config.lua (`standPanel`, `standBreaks`, `upgradeAnimation`,
  `upgradeRibbon`, `upgradeWave`, `placementPulse`; a missing line means on) and
  they show at the next opening of the stand or the next upgrade. Seen in game:
  the tab with its rows, its picture and its upgrade clip playing; a switch saved
  from it and the break switch at a stand were not tried yet.

**Update the server and every client together.** A 0.2.4-beta client on a
0.2.5-beta server shows no stand column or stand panel, loses the structure health row and shows
chest slots, Pal EXP, torches and the Palbox on the old schedule, from level 1. With a chest cap above 42 it loses its whole Growing Grounds preview. A config.lua or world section from 0.2.4 has no start levels and
keeps its old rules (every bonus from level 1, chest caps in steps of 6), so an update takes
nothing away and adds nothing until you choose a start level.

See [release notes](publishing/release-0.2.5-beta.txt). Historical notes remain in
[publishing/](publishing/).

## Testing and current limits

Tested with Palworld **v1.0.5.102999** and UE4SS Palworld fork **2281fa31**, using
the Windows game and server executables through Proton/Wine, on a dedicated server
with one client, in English.

For 0.2.5, seen in game: a Guild Chest at +14 slots at base level 24, the chest
label and the stand column drawn with their menus, and the stand's group clicks
reaching the server, which kept the group in its file across restarts, and the
stand panel drawn at an Ancient stand with the base's values. The per-Pal fight
switch the stand uses was tried in game; break hours were tried on a test copy of
the server (11 Pals on break, their own work lists back after a restart). The
fight filter with real passing wild Pals, a Lucky Pal, the SAN rest, a setting
changed from the stand panel, the stand on a host or in solo, and an old config.lua kept on its old rules have not been
seen in game yet.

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
