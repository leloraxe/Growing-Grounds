# Growing Grounds

![Growing Grounds, the ultimate base upgrade mod: eight tiles light up in turn, one per feature, from base range to the base glyph.](assets/showcase/banner/growing-grounds-banner-glance.webp)

**Your base grows with every upgrade: more room, more storage, tougher walls, and a look all your own.**

## Customize Base · 0.4.0-beta

**Base shapes are experimental and off by default.** Try them on a disposable world copy. Existing bases keep their circles. The host can enable **Base shapes** in Growing Grounds under **Mod Settings**, choose a default for new bases and allow individual Palbox changes. Restart after changing these settings.

At the Palbox, open **Base Upgrade → Customize Base → Shape**. Choose a circle, square, hexagon, octagon, pentagon, triangle, rounded square, rectangle, oval or capsule. Rotate in 15° steps. The dots show the original circle. The plan shows the area in square metres and its percentage of the circle.

| Sizing | When to use it |
| --- | --- |
| Same area | Keep your building area while changing its layout. |
| Enclose circle | Keep the space inside your old circle and gain room at the edges. |
| Fit inside | Stay within the original circle. |

Choose **Cancel** to discard the preview. On **Apply**, the host checks existing structures, workstations and room for future base growth. The game also counts some mineable rocks. Try **Enclose circle** to keep those inside. In multiplayer, wait for the host to confirm the new outline.

**Changing the shape or sizing costs 1,000 Gold Coins by default.** The Palbox shows the price above Apply. A single change can include both edits. The player who applies it pays from their own inventory. Rotation alone, previews, canceled or rejected changes and the first Palbox default are free. Hosts can change **Shape change price** in Mod Settings or set `baseShapePrice` in `config.lua` and restart. Set it to 0 for free edits.

You can use base storage to build in the extended corners. Pals can pick up construction jobs there. Leave them a clear path and allow a few seconds for assignment. The game’s base indicator still follows the inner circle and may disappear in a corner.

Keep the host's `base-shapes.txt` with the corresponding world. For rollback, restore the world and mod folders from the same backup.

## Field Research Lab · 0.3.11-beta

**Field Research and Ascension are experimental and off by default.** Finish active research and back up your world and every `BaseRangeGrowth` folder together before updating. To try the new lab, use a disposable copy and set `ascension = true` in `config.lua` on the host and every client before loading it. Keep it enabled for that copy. Removing the definitions can cost you buildings and research. To go back, restore the matching world and mod backups together. Restoring a backup also rolls back progress since that backup.

The Field Lab shares the Labor Lab technology, material cost, placement preview and collision. When construction finishes, a stone platform with clipped corners and a small holographic map appears. A narrow light scans the decorative map when the camera is within 16 meters. The deck stays clear when idle. Palworld supplies the workstation for the active project according to the work skill it requires. Existing Field Labs pick up the same look automatically. The display is cosmetic and local to each player. Give it a few seconds after entering a world or finishing construction.

The guild shares one active project at a time. For Labor research, Pals at separate bases can work on that project together. Assign one qualified Pal to a Labor Lab at each base. Finish all regular research across both labs to reveal their white Ascension tabs together. Choose any Labor upgrade first. Field upgrades still follow their own sequence.

- **Pal Labor Research Lab** grants Prosperity for faster expeditions and extra rewards, Overdrive for the work speed of base Pals, Genesis for breeding and egg incubation, and Eden for crop growth.
- **Field Research Lab** grants Abundance for wild Pal loot quantity, Fortune for schematic drop chances and Deep Waters for a second fishing loot draw, in that order.

Prosperity adds 100% of the base expedition rewards and halves expedition time after the regular Lumbering and Mining reductions. With those upgrades, a 30-minute expedition takes about 19 minutes 30 seconds before Prosperity and 9 minutes 45 seconds afterward. The destination list can show the unmodified duration. Check the station countdown after launching.

The four Labor upgrades share a single level 10 row. Each requires a Pal with Handiwork 10. Your guild can complete them in any order, one project at a time. Completed upgrades from earlier builds carry over.

- Genesis doubles breeding and incubation speed after regular research. Incubation goes from 1.60× to 3.20×.
- Eden doubles crop growth speed after regular research, from 1.35× to 2.70×. Palworld adds other base bonuses separately. For example, a base with an extra 50% growth bonus goes from 1.85× to 3.20×.

All existing project IDs stay the same. Finish any active project before updating.

Hunting adds 2% item quantity per mastery on wild Pal defeats, up to 18%. Deep Angling adds 10 percentage points to the chance of extra fishing loot.

Scavenger gives each eligible optional item slot up to 10 extra percentage points, capped at 100%. For example, a 25% slot becomes 35%. The server checks what the chest already contains and gives the opener a chance to receive missing loot only after a successful opening. It uses the chest’s loot table or its matching world spawner. It skips unknown sources, empty chests, guaranteed and disabled slots, and any slot whose items are already present. A full inventory can leave the bonus on the ground.

Overdrive adds one base work-speed bonus to each work type. On Palworld 1.1.1 the game can count the same bonus twice for jobs that already have their own research. Growing Grounds corrects those duplicate values when Labor research is complete and the guild’s job bonuses match the research table. Overdrive leaves incubation and breeding alone. The regular Kindling and Cooling research lines each offer 30% hatching speed.

The optional Palished integration now checks whether the Pal counts can move with the header when the HUD changes.

## How to install

![How to install Growing Grounds: five steps and where each file goes](assets/showcase/install/install-growing-grounds.png)

You need **Palworld 1.1 on Steam** and a free mod loader, **UE4SS for Palworld 4.0.0**. It is not in this download.

1. **Close Palworld.**
2. **Open your Palworld folder.** In Steam, right-click Palworld, then **Manage**, then **Browse local files**.
3. **Get UE4SS, once for all your mods.** Mods already work in your game? Skip this step. If not, download **UE4SS-Palworld.zip** from [UE4SS for Palworld 4.0.0](https://github.com/Okaetsu/RE-UE4SS/releases/tag/palworld-4.0.0), open `Pal` › `Binaries` › `Win64`, and unzip it there. You now see `dwmapi.dll` and a `ue4ss` folder.
4. **Drop the `BaseRangeGrowth` folder into `Pal` › `Binaries` › `Win64` › `ue4ss` › `Mods`.**
5. **Start Palworld.** The six base bonuses are in your world's World Settings; everything else is in Settings, **Mod Settings**, **Growing Grounds**.

**Only ONE UE4SS.** Two loaders crash the game. We test with the UE4SS from step 3. If you use the Steam Workshop UE4SS instead, put the `BaseRangeGrowth` folder in `Mods` › `NativeMods` › `UE4SS` › `Mods`. We have not tested that one yet.

**Playing together?** The server (or the host) AND every player need it, the same version.

**Before removing Growing Grounds**, see the rollback instructions in INSTALL.txt. If you enabled Field Research, restore the world and mod folders you backed up before enabling it.

**Stuck?** Tell us on Nexus, CurseForge or GitHub: every report helps.

## At a glance

- **Bigger bases:** your base's range grows with every upgrade, up to twice as wide.
- **Roomier chests:** up to 25 extra slots in chests and food boxes.
- **Smart chests:** quick-sorting sends items back to the chest that held them, even once it ran empty.
- **More Palbox boxes:** from 32 boxes up to 64.
- **Torches that last:** torches in your base burn up to 4.5 times longer.
- **Walls that hold:** what you build in your base gets up to 4.5 times its HP.
- **Pals that learn on the job:** base Pals earn up to +150% EXP.
- **A Monitoring Stand with rules:** break hours, break groups, rest on low SAN, eat their fill, and which wild Pals to fight.
- **Base card:** the Pals that need you, egg, workbench and expedition timers, and who works, in one card.
- **Base care:** sleepy Pals laid on their bed, stuck Pals freed, beds counted only for Pals that sleep.
- **More working Pals:** the game's limit of 50 working Pals in a base goes up to 150.
- **Crowded bases:** Pals outside your view are updated less often, for a smoother frame rate in a busy base.
- **Base colours:** research 17 colours in the lab (3 more are free), then paint your Palbox and border.
- **A sphere in the dock:** throw a Pal Sphere at your Palbox and it stays in the dock.
- **Base glyphs:** a sign over your Palbox, earned by deeds, seen from far away.
- **A lab in colour:** each research tree, its levels, nodes and background in the colour of its work.
- **An upgrade you can see:** a wave crosses your base and its border steps out.

Every feature can be turned off in Settings, **Mod Settings**, **Growing Grounds** (or in **config.lua** on a dedicated server). The six base bonuses are set per world in **World Settings**. **More working Pals** changes nothing until you raise the game's own slider.

## Bigger bases

Each base upgrade widens your base's range by 4%, up to twice as wide. The game's own upgrade screen shows what the next level brings.

![In game: the Base Level 24 screen lists the next bonuses (range, chest slots, Palbox boxes, torch time, structure HP, Pal EXP), the base is upgraded, and Base Level 25 appears over the base.](assets/showcase/refresh/growing-grounds-base-upgrade.webp)

## Roomier chests

From base level 11, every chest, Feed Box and Cold Food Box in your base gets one more slot per level, up to 25 extra. A slot in use is never taken away.

![In game: an empty Metal Chest in a level 19 base, 24 slots and 10 more, with "+10 slots" in its title bar.](assets/showcase/growing-grounds-chest-empty.png)

## Smart chests

A base chest remembers every kind of item it has held, even once a build, a workbench or the lab has used it up. Quick-sort your inventory in the base (**R** in the inventory, **Easy Bulk Storage**, **Stow**) and those items go back to the chest that remembers them, even an empty one at the far end of the base. A chest follows its filter: it only remembers what its filter lets in, and forgets an item when you take the last of it out by hand or set the filter to shut it out. Your exclusion list is kept; eggs, weapons and armour stay with you, and a chest locked by another player or by a password, or closed to your guild role, is never filled. Turn it off with **Chests remember their items** in Mod Settings.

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

## Base card

In a base, the base panel reads as one card in the game's own look. Under Base Info come the game's missions, then **Needs you** names the Pals that are sick, injured, hungry or low on SAN, each with its picture, worst first. **Base timers** counts down eggs hatching, workbench queues and expeditions, soonest first, with the game's own times, and **Pal Work Mode** shows how many Pals work, idle and sleep. Away from your base the timers sit under the quest tracker. It only reads what your game already knows; each player can turn it off in Mod Settings.

![In game, left: the base card with the missions under "Base Info", "Needs you" (three Pals with their pictures: two injured, one low on SAN), "Base timers" (Egg ×10, Ready) and "Pal Work Mode" (Working 5, Idle 4). Right, away from the base: the timers alone under the quest tracker.](assets/showcase/base-card.png)

## More working Pals

The game stops at 50 working Pals in a base. With Growing Grounds, the game's own working-Pals slider in World Settings goes up to 150 (on a dedicated server, **BaseCampWorkerMaxNum** in PalWorldSettings.ini, with the mod on the server). Nothing changes until you raise it yourself; how many Pals a base then takes still grows with its level. **Keep the mod installed in a world set above 50:** loaded without it, the game counts 50 again and removes the Pals above its count when a player walks into the base.

## Crowded bases

A base full of Pals slows the game down, because the game updates every Pal within 50 m at full rate, even the ones behind you. While you stand in a base, Growing Grounds eases the Pals outside your camera's view: they move and update less often, and take their full rate back as they come into view. Nothing in view is updated less often than the game does, a Pal hidden by a wall in front of you included. **Ease Pals out of view** in Mod Settings is a slider from 0 to 10: it starts at 3, each step eases a little more, and **0 turns it off** and gives the game's own behaviour back. It is a choice of your own machine; it is off on a dedicated server and where you host other players. Tell us what it changes in your base: how many Pals, and your frame rate before and after.

## Base colours

Research one of 17 colours at the end of a lab tree; it takes a Pal with work level 8 in that tree's work. Then open Base Upgrade at your Palbox: a card beside it paints the Palbox and your base's border, for every player to see. The game's teal, Plum and Rose are always free. The lab itself takes each work's colour too, its Lv.8 band included.

![In game: the card beside the base menu: the colour swatches, colours not yet researched greyed with a lock, then the glyph grid and the glyph's size, height, brightness and Faces you.](assets/showcase/glance/base-look-card.jpg)

## A sphere in the dock

Throw a Pal Sphere at your own Palbox and it takes the place of the sphere in the dock, for every player to see. The sphere is used up. Pick the docking effect you like in Mod Settings.

![In game: a Pal sphere is thrown at the Palbox and docks with a burst, then a close-up of the dock as green, yellow and red spheres click in.](assets/showcase/refresh/growing-grounds-dock-spheres.webp)

## Base glyphs

A glowing sign hangs over your Palbox in your base's colour, so you know where your base is from far away. Your guild earns glyphs by deeds: the camp, star, leaf, heart and bolt are free, the guild knot comes with a second member or a second base, each tower boss you beat gives its crest, each solo arena rank its own, and many more deeds open one each, from finding a cave to beating an alpha at night. At your Palbox, pick the glyph, its size (10 to 30 m), its height (10 to 80 m), its brightness, its opacity, and whether it faces you or turns slowly; every player sees it. Up close it fades, so it never blocks your view.

![In game: from far away, a yellow glyph marks the base over the trees; the view flies in and stops with the whole glyph in frame.](assets/showcase/glance/glyph-fly.webp)

## An upgrade you can see

When your base levels up, a wave of light runs over the ground from the Palbox to the edge, the border steps out to its new size, and a glow rises. Placing a Palbox sends one pulse to its edge too. Each player can turn these effects off in Mod Settings.

## Your world, your rules

Every number above is a default. Change it in World Settings, even the base level each bonus starts at, or in config.lua on a dedicated server. Everything else, colours and glyphs included, is in Settings, Mod Settings, Growing Grounds: what only you see, and the rules of the worlds you host.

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
   files and the server's `stand-state.txt`, `base-shapes.txt` and `chest-memory.txt` when updating. Add new options from the supplied default config as needed.
4. Restart the server and clients. Allow up to five seconds for the initial row.

**Older configurations:** `maxRangePercent=200` is read as a **+100% bonus**,
with the previous cap preserved. New configurations use `maxRangeBonusPercent=100`.
Existing worlds keep their effective limit; saving World Settings converts the
old key automatically. Choose a higher cap explicitly if you want more room.
Existing `growthPercentPerLevel` values are used again, independently of the
cap, within 0–20%. `0` keeps range growth off; a missing value defaults to 4%.

See [INSTALL.txt](INSTALL.txt) for configuration and removal. Before removing the mod, see
[Going back to the game's sizes](#going-back-to-the-games-sizes).
Use your existing loader installation; the mod does not bundle UE4SS or require
PalSchema. Steam Workshop deployment of this mod remains unverified.

## Going back to the game's sizes

If you enabled Field Research, restore the world and mod folders you saved before enabling it. The size reset does not remove Field Labs or convert research. The steps below apply to worlds that kept Field Research off.

Before removing the mod, set `resetToVanilla = true` in the server's `config.lua`, restart and load the world. Bases, chests and feed boxes go back to the game's sizes: items in a chest's extra slots move down into its free slots, and a chest too full to shrink is named in the server's `UE4SS.log` until you empty it. Each player then joins and moves their Pals out of the boxes past the 32nd; the mod never moves or deletes a Pal, and a player who is offline keeps those boxes until they join. Once the log says "reset complete" for the chests and "Palbox reset complete", save, then remove the mod from the server and every game. In a world set above 50 working Pals, first take the extra Pals of each base back into the Palbox and lower the game's working-Pals setting to 50 or less: without the mod the game counts 50 again and removes the Pals above its count when a player walks into the base. Apart from those working Pals, nothing is lost without the reset: chests keep their extra slots and what is in them, and a Pal left past box 32 stays in the save, beyond the game's 32 boxes, until the mod is back (tried in a solo world). A colour researched in the lab is lost without the mod. [INSTALL.txt](INSTALL.txt) has every step in its "Remove/reset" part.

## What changes in 0.3.11-beta

Read the [Field Research Lab and Ascension release notes](publishing/release-0.3.11-beta.txt) for the new projects, setup and rollback. Palished remains optional.

## What changes in 0.2.12-beta

- Settings preview timers now stop when you leave the map or replace the
  settings window. This addresses a crash when loading a world after
  opening Mod Settings at the title screen.
- Compatible versions of Palished can position Base Info separately when
  the HUD gets crowded. Missions, timers and work stay together. Growing
  Grounds also works on its own with the same layout as before.
- This update builds on 0.2.10-beta. Gameplay, defaults and save formats
  stay the same. Back up the world and each mod folder, then update the
  server and clients together. [INSTALL.txt](INSTALL.txt) covers the files
  to keep and how to return to 0.2.10-beta.

## What changes in 0.2.10-beta

- **More working Pals:** the game's limit of 50 working Pals in a base goes up to 150. The
  game's own working-Pals slider in World Settings simply goes further (on a dedicated server,
  `BaseCampWorkerMaxNum` in PalWorldSettings.ini, with the mod on the server); nothing changes
  until you raise it. Keep the mod installed in a world set above 50: without it the game
  counts 50 again and removes the Pals above its count when a player walks into the base.
- **Crowded bases:** while you stand in a base, the Pals outside your camera's view are
  updated less often, for a smoother frame rate in a busy base. **Ease Pals out of view** in
  Mod Settings goes from 0 to 10 and starts at 3; 0 turns it off and gives the game's own
  behaviour back. Your own machine only: off on a dedicated server and where you host
  other players.
- Update the server and every client together.
  See [release notes](publishing/release-0.2.10-beta.txt).

## What changes in 0.2.9-beta

- **Base card:** the base panel as one card: the game's missions under Base Info, the Pals
  that need you with their pictures (in place of the game's list of five Pals), eggs, workbench queues and expeditions counting down, and how many Pals
  work, idle and sleep. Outside a base the timers sit under the quest tracker. Turn it off in
  Mod Settings to get the game's own panel back.
- **Smart chests:** a base chest remembers what it held; quick-sorting at the base (R, Stow)
  sends those items back to it, even once it ran empty. Taking the last out by hand makes it
  forget. The host keeps `chest-memory.txt`.
- **Base care follows Palished 1.7.0:** Palished 1.7.0-beta no longer runs the Pal beds, the
  stuck-Pal rescue or the bed count; beside it, Growing Grounds runs them itself, even when
  Palished's kept `config.lua` still lists them. Beside an older Palished that runs them,
  Growing Grounds still leaves them to it.
- Update Growing Grounds and Palished together, and the server and every client together.
  See [release notes](publishing/release-0.2.9-beta.txt).

## What changes in 0.2.8-beta

- **Every setting in one place:** Settings, Mod Settings, Growing Grounds holds every
  setting but the six base bonuses, which stay per world in World Settings. **For hosts:**
  the World Settings rows Base colours, Colour research and Base glyphs are gone and their
  saved lines are not read: one you turned off there is on again until you turn it off in
  Mod Settings (or `config.lua` on a dedicated server).
- **Base care, moved from Palished:** sleepy Pals laid on their bed, stuck base Pals put
  back on the ground, the bed count leaving out Pals that never sleep. While Palished or
  Palatable runs one of them, Growing Grounds leaves it to that mod.
- **Pals eat their fill** at the Monitoring Stand, from the game's 50 % up to 95 %.
- **Smoother:** no more small hitch every second before a world is loaded, and a lighter
  building walk on servers with many buildings.
- The colour card: bigger squares, glyphs in pages, a note when the server runs another
  version. A lighter download (5.6 to about 3.1 MB).

Update the server and every client together. See [release notes](publishing/release-0.2.8-beta.txt).

## What changes in 0.2.7-beta

- **Made for Palworld 1.1.** Tested with Palworld v1.1.0.106683 and UE4SS for Palworld
  4.0.0. Every game function and picture the mod uses is still there in 1.1. A screen the
  game is still loading can refuse a hook for a moment: the mod now tries again quietly
  instead of writing an error.
- **A lab in colour.** Each research tree takes the colour of its work: its Lv.1 to Lv.8
  bands (the icons a little brighter at each level), lines, header, texts, nodes, scrollbar
  and background, a grid of the work's icons that drifts slowly and follows the scroll,
  the empty strip under the last band taken out of the scroll, and the "Research in progress"
  bar in the colour of what is being researched, with a badge of its icon and level. Two rows in Mod Settings > Growing Grounds > Research lab,
  both on by default: "Research lab in each work's colour" and "Research lab background in
  motion"; they follow at the next time you open the lab, and off gives the game's gold back.
  They change what you see on your own screen only.
- **More glyphs.** 22 more, 38 in all: the star, leaf, heart and bolt are free like
  the camp, and 18 more each have a deed of their own (the card names it). The guild
  knot also comes with a second base of your guild, so a solo player can earn it.
- **Two free colours.** Plum and Rose, open to every guild from the start like the
  teal, at their own softer glow: 19 colours and the teal in all.
- **Glyph opacity.** A new Opacity line in the glyph's look: 20 to 100 %, 60 % by
  default (100 % is the solid look of 0.2.6). A base's chosen opacity is kept.
- **A wider card.** 7 columns and bigger squares, the free colours and glyphs first.
- **Lighter when bases come into sight.** A base seen for the first time gets its
  colour, glyph and dock sphere one costly step a second instead of all at once, and
  screen hooks go in when the game announces the screen. No FPS benchmark is claimed.
- **Texts.** The new rows and names have texts in all 17 languages of the game; they
  are machine translations and have not been checked.

**Update the server and every client together.** Keep `config.lua`,
`world-settings.ini` / `.bak`, `stand-state.txt`, `base-look.txt`, `base-glyph.txt`
and `dock-sphere.txt`. A config.lua from 0.2.6 has no `researchColors` or
`researchParallax` line: both are on. A 0.2.6-beta client on a 0.2.7-beta server sees
glyphs 1 to 16 only, and every glyph solid.

See [release notes](publishing/release-0.2.7-beta.txt). The 0.2.6-beta changes (base
colours, base glyphs, dock spheres) are in [its notes](publishing/release-0.2.6-beta.txt);
historical notes remain in [publishing/](publishing/).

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
looks were); a second player; the new height steps above 45 m in the author's own game;
in the lab in each work's colour (seen on 15 December 2026 on Palworld 1.1, eight trees with
their Lv.8 band, no error), the "Research in progress" bar while a research runs and the two
switches turned off while the lab is open; the Ultimate, Exotic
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
`standRestSanity`, `standEatFill`, `standGroupBreakHours`.
Base look: `baseColors`, `dockSpheres`, `dockEffect` (your own display choice).
Chests: `chestMemory` (host), `chestLabel`.
Visual options: `upgradeAnimation`, `upgradeWave`, `upgradeRibbon`,
`upgradeEffectHeight` (centimetres), `placementPulse`, `basePanel`.
Crowded bases: `crowdRelief` (0 to 10, your own machine).

There are no mod keyboard shortcuts or hot reload. An old `debug=true` setting
is ignored. Animations start automatically after a qualifying base upgrade.

## Share your experience

We'd love to see how Growing Grounds fits into your world! Leave a comment,
share a clip, or report a bug on
[Nexus Mods](https://www.nexusmods.com/palworld/mods/6047?tab=posts),
[CurseForge](https://www.curseforge.com/palworld/lua-code-mods/growing-grounds) or
[GitHub](https://github.com/leloraxe/Growing-Grounds/issues) so we can investigate and improve it. Game/UE4SS versions, your host/client setup
and steps to reproduce a problem are especially helpful. Please remove personal
information from logs before sharing them. You can also join [LeLorax’s Workshop](https://discord.gg/jj2YHpWjft).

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

Made with OpenAI Codex and Claude under LeLorax's direction. Gameplay images
are captured in game. No third-party game files are bundled.

Growing Grounds is unofficial. Palworld and its game assets belong to their
respective owners. Follow [Pocketpair's mod guidelines](https://guideline.palworldgame.com/palworld-mod-guideline).

All rights reserved. Downloading and using the mod is allowed. Redistribution,
published modifications and reuse require permission; see [LICENSE.txt](LICENSE.txt).
