# Growing Grounds

![Growing Grounds with the game's actual Base Upgrade rewards.](https://raw.githubusercontent.com/leloraxe/Growing-Grounds/0f2bf0dd276c5a7782522bb1a9fc2591c03937aa/assets/showcase/refresh/growing-grounds-banner.png)

Give your base room to grow—and enjoy the moment it does. Every base upgrade brings more range, more chest slots, more Palbox boxes, longer-burning torches, more EXP for the Pals working there and more HP for what you build, with current and next values shown in the game's own menu.

![Default radius illustrated to scale: 35 m at level 1, 49 m at level 11, 70 m at level 26.](https://raw.githubusercontent.com/leloraxe/Growing-Grounds/0f2bf0dd276c5a7782522bb1a9fc2591c03937aa/assets/showcase/refresh/growing-grounds-range.png)

Choose your gain per upgrade and maximum bonus independently. Defaults give +4% per upgrade, capped at +100%. Nearby bases can limit expansion. Each upgrade celebrates with the blue wave and rising glow.

![Chest bonus: 18 bonus slots spread across the 35 base levels, 10 of them by level 19. The game's empty Metal Chest window at base level 19 shows +10 slots in its title bar, with its 10 bonus slots outlined.](https://raw.githubusercontent.com/leloraxe/Growing-Grounds/0f2bf0dd276c5a7782522bb1a9fc2591c03937aa/assets/showcase/refresh/growing-grounds-chests.png)

Chests gain up to 18 bonus slots, spread across the base levels, and the Feed Box and Cold Food Box grow the same way. Guild Chests receive the bonus once for their shared inventory. Occupied extra slots stay until emptied when you lower the cap.

![Regular Palbox capacity illustrated: 32 starting boxes to 64 total boxes, with whole boxes unlocking gradually.](https://raw.githubusercontent.com/leloraxe/Growing-Grounds/0f2bf0dd276c5a7782522bb1a9fc2591c03937aa/assets/showcase/refresh/growing-grounds-palbox.png)

Start with 32 boxes and grow to 64 total—or choose your own start and maximum, such as 1 → 16. Your guild's progression applies once; extra bases do not multiply it. Occupied, locked or open boxes are kept. Global Palbox storage is unchanged.

![Torch burn time: +350% at base level 35 by default, 4.5 times the native time, spread across the 35 base levels; +230% at level 23. The game's Base Level Reward screen at level 23 shows Torch Burn Time 230% to 240%.](https://raw.githubusercontent.com/leloraxe/Growing-Grounds/0f2bf0dd276c5a7782522bb1a9fc2591c03937aa/assets/showcase/refresh/growing-grounds-torch.png)

Torches inside your base burn longer as it levels up: by default +10% at level 1 and +350% at level 35, so a torch lasts 4.5 times its native time. The Torch, Wall Torches, Candle Stand, Fire Stand and Fireplaces count; lamps and campfires do not. Set the bonus at the last level anywhere from 0 to +1000%; 0 turns it off. The server decides it, so update the server and every client together.

![Base Pal EXP bonus: +70% at base level 35 by default, spread across the 35 base levels; +48% at level 24. The game's Base Level Reward screen at level 24 shows Base Pal EXP 48% to 50%.](https://raw.githubusercontent.com/leloraxe/Growing-Grounds/0f2bf0dd276c5a7782522bb1a9fc2591c03937aa/assets/showcase/refresh/growing-grounds-palexp.png)

The Pals working at a base earn more EXP as it levels up: by default +2% at level 1 and +70% at level 35, on top of what the game gives them for their work. EXP items give what the game gives, with no bonus. Set the bonus at the last level anywhere from 0 to +350%; 0 turns it off.

![Structure HP bonus: +350% at base level 35 by default, 4.5 times the native HP, spread across the 35 base levels; +240% at level 24. The game's Base Level Reward screen at level 24 shows Structure Health 240% to 250%.](https://raw.githubusercontent.com/leloraxe/Growing-Grounds/0f2bf0dd276c5a7782522bb1a9fc2591c03937aa/assets/showcase/refresh/growing-grounds-structure.png)

What you build inside a base gets more HP as it levels up: by default +10% at level 1 and +350% at level 35, so a structure has 4.5 times its native HP. A damaged structure keeps its share of health when its maximum grows. Set the bonus at the last level anywhere from 0 to +1000%; 0 turns it off.

![The eight settings as World Settings sliders with their defaults and limits: range gain per upgrade +4% (off to +20%), maximum range bonus +100% (off to +300%), maximum bonus chest slots 18 (off to 42), starting Palbox boxes 32 and maximum total 64 (1 to 96 each), torch burn time bonus +350% (off to +1000%), base Pal EXP bonus +70% (off to +350%), structure health bonus +350% (off to +1000%).](https://raw.githubusercontent.com/leloraxe/Growing-Grounds/0f2bf0dd276c5a7782522bb1a9fc2591c03937aa/assets/showcase/refresh/growing-grounds-settings.png)

Eight controls at the end of the game's custom World Settings: range gain, range cap, chest slots, starting and maximum Palbox boxes, and the torch, Pal EXP and structure health bonuses. Dedicated servers use config.lua. The server decides every bonus, so update the server and every client together.

## Install or update

Requires a compatible **UE4SS loader for Palworld**, installed separately.
The loader must provide `ExecuteInGameThreadWithDelay` and
`LoopInGameThreadWithDelay` (available in the tested Palworld fork **2281fa31**).
Install Growing Grounds on the **host/server and clients**; update both sides
for this version's settings and server-supplied next-range preview.

1. Save and close the game/server, and keep a world backup.
2. Copy the `BaseRangeGrowth` folder into your existing UE4SS `Mods` folder.
   A manual loader normally uses `Pal/Binaries/Win64/ue4ss/Mods/`.
   An existing Workshop loader uses `Mods/NativeMods/UE4SS/Mods/`.
3. Preserve your `config.lua` preferences and any `world-settings.ini` / `.bak`
   files when updating. Add new options from the supplied default config as needed.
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

## What changes in 0.2.4-beta

- **Pals that learn on the job.** The Pals working at a base earn more EXP as it
  levels up: +2% at base level 1, +70% at level 35 by default, on top of what the
  game gives them for their work. EXP items give what the game gives, no bonus.
  The new setting `maxPalExpBonusPercent` (0..350; the slider moves in steps of 5)
  sets the bonus at the last level, and 0 turns it off.
- **Walls that hold.** What you build inside a base gets more HP as it levels up:
  +10% at base level 1, +350% at level 35 by default, 4.5 times the native HP at
  the last level. A damaged structure keeps its share of health when its maximum
  grows. The new setting `maxStructureHealthBonusPercent` (0..1000; steps of 10)
  sets the bonus at the last level, and 0 turns it off.
- **A pulse when you place a Palbox**, from the Palbox to its boundary over the
  terrain (`placementPulse=false` turns it off). Every ground pulse is a little
  more opaque. Away from your bases, the Palbox you hold shows your guild's boundary.
- The reward screen shows eight cells in four rows. Growing Grounds' World Settings
  rows now sit at the end of the custom list: moving them left the game's Random
  Pal Mode blank when creating a new world.

**Update the server and every client together.** A 0.2.3-beta client on a
0.2.4-beta server shows neither new bonus and loses the outer boundary preview
while the Pal EXP bonus is above 0; `maxPalExpBonusPercent=0` on the server avoids
that until everyone has updated. Existing settings keep their values; each world
gains the two new lines at its next save, which older versions ignore.

If upgrading from 0.2.0-beta, first follow the
[0.2.1-beta notes](publishing/release-0.2.1-beta.txt): preserve your settings,
remove the GG launcher wrapper and replace the mod folder as explained in
[INSTALL.txt](INSTALL.txt). The old `automaticBackups` option is ignored.

See [release notes](publishing/release-0.2.4-beta.txt).
Historical notes remain in [publishing/](publishing/).

## Testing and current limits

Tested with Palworld **v1.0.5.102999** and UE4SS Palworld fork **2281fa31**,
using the Windows game and server executables through Proton/Wine, on a
dedicated server with one client. Checked in game across the alpha versions: radius replication
from server to client, the Base Upgrade rows, chest growth and shrinking with
occupied slots kept across a restart, and the upgrade celebration.

For the beta, the dedicated-server test checked Palbox growth, client slot
replication, occupied boxes retained after lowering the cap, and empty-box
shrinking and regrowth. An older solo world expanded to 50 boxes at base level
19. Two Pals placed in box 50 remained in their slots after saving, restoring a
verified archive and restarting the game. The English Base Upgrade panel's
five rows were also checked in game.

Default 0.2.1 rewards and the five World Settings controls were checked natively
through Proton/Wine before the final audit refactor. Its centralized settings and
widget-lifecycle fixes are covered by automated checks, and 0.2.2 to 0.2.4, built on
them, ran in game on a dedicated server. Smaller starting Palbox capacities and
their save/reload lifecycle remain unverified.

For 0.2.4, seen in game on a dedicated server with one client, in English: the
eight-cell reward grid at base level 24, the Pal EXP slider in World Settings, the
server granting Pal EXP to base Pals, two EXP scrolls earning no bonus, 537 of 629
structures set to their base bonus, and the pulse when a Palbox is placed. After the
release, also in game: a damaged structure at its raised HP (8,488 / 8,500 at level
24) offering Repair, raid EXP earning the bonus, and a new world's World Settings with
Random Pal Mode working beside Growing Grounds' rows, and, with an electric Pal on a
generator, every EXP step the base's Pals received earning the bonus.

For 0.2.3, seen in game on a dedicated server with one client, in English: the
reward grid at base level 23, and the server log reporting 3 torches written and
2 lit torches extended at start (3 and 3 after later restarts). A Pal relighting a
torch at night, the grid with two or three task rows and non-English layouts have
not been seen in game yet: automated checks only. The longer burn itself was timed
on a test copy of the server, not watched in game.

For 0.2.2, seen in game on a dedicated server with one client, in English: the
"+10 slots" label on a Metal Chest and on the Guild Chest, a Cold Food Box grown
from 30 to 40 slots with a Pal eating from the last one, and the boundary of a
Palbox being placed taking the guild's radius. Its timing when the Palbox is taken
in hand, the placement boundary on a host or in solo, and translated or long chest
names have not been seen in game yet.

### Known limits

This is a beta. These still need broader in-game verification:

- larger guilds with multiple simultaneous clients;
- other Palbox capacity mods installed alongside;
- saving World Settings and starting a new world;
- placement rejection near another base;
- Pal work and resource access throughout the expanded area;
- carriers filling the extra slots of chests and feeding boxes;
- the full reset and removal lifecycle;
- other range mods installed alongside;
- native Windows for this beta, long sessions and other hardware.

The mod's texts follow the game's language, in the 17 languages Palworld
ships. They were written with the game's own vocabulary but not reviewed by
native speakers: corrections are welcome. The celebration can
start late after closing the Palbox; the gameplay radius is already updated.

On a client, while the server's preview is missing or out of date, Base Upgrade keeps
its last complete Growing Grounds values, or shows no Growing Grounds row on a first open.
At the maximum base level only the next value is hidden. With `resetToVanilla=true`
all Growing Grounds rows are hidden.

The server owns gameplay radius. Animation changes the visible boundary only.
Existing bases are not moved or deleted. Overlapping original base circles do
not receive extra growth; other nearby bases may reach a lower cap.

## Configuration

Gameplay options: `growthPercentPerLevel`, `maxRangeBonusPercent`, `maxChestBonusSlots`,
`startingPalboxBoxes`, `maxPalboxBoxes`, `maxTorchBonusPercent`, `maxPalExpBonusPercent`, `maxStructureHealthBonusPercent`, `resetToVanilla`.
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
