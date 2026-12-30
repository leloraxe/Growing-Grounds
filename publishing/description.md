![Growing Grounds, the ultimate base upgrade mod: eight tiles light up in turn, one per feature, from base range to the base glyph.](https://raw.githubusercontent.com/leloraxe/Growing-Grounds/cfae176f2754af9a8993ae77dc3b441d3d5daf92/assets/showcase/banner/growing-grounds-banner-glance.webp)

**Your base grows with every upgrade: more room, more storage, tougher walls, and a look all your own.**

## How to install

![How to install Growing Grounds: five steps and where each file goes](https://raw.githubusercontent.com/leloraxe/Growing-Grounds/cfae176f2754af9a8993ae77dc3b441d3d5daf92/assets/showcase/install/install-growing-grounds.png)

You need **Palworld 1.1 on Steam** and a free mod loader, **UE4SS for Palworld 4.0.0**. It is not in this download.

1. **Close Palworld.**
2. **Open your Palworld folder.** In Steam, right-click Palworld, then **Manage**, then **Browse local files**.
3. **Get UE4SS, once for all your mods.** Mods already work in your game? Skip this step. If not, download **UE4SS-Palworld.zip** from [UE4SS for Palworld 4.0.0](https://github.com/Okaetsu/RE-UE4SS/releases/tag/palworld-4.0.0), open `Pal` › `Binaries` › `Win64`, and unzip it there. You now see `dwmapi.dll` and a `ue4ss` folder.
4. **Drop the `BaseRangeGrowth` folder into `Pal` › `Binaries` › `Win64` › `ue4ss` › `Mods`.**
5. **Start Palworld.** The six base bonuses are in your world's World Settings; everything else is in Settings, **Mod Settings**, **Growing Grounds**.

**Field Research and Ascension are experimental and off by default.** Finish active research and back up your world and every `BaseRangeGrowth` folder together before updating. To try the new lab, use a disposable copy and set `ascension = true` in `config.lua` on the host and every client before loading it. Keep it enabled for that copy. Removing the definitions can cost you buildings and research. To go back, restore the matching world and mod backups together. Restoring a backup also rolls back progress since that backup.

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

## Field Research Lab and Ascension

Build a second stand with the Labor Lab technology and materials. Research Hunting for more wild Pal drops, Fishing for extra loot and Exploration for extra chest loot. Finish regular research at both stands to unlock Ascension. At the Labor Lab, choose any of four Handiwork 10 projects for expeditions, work speed, breeding and incubation, or crop growth. The Field Lab offers three upgrades in order for wild Pal drops, schematics and fishing. Your guild shares one active project.

## Bigger bases

Each base upgrade widens your base's range by 4%, up to twice as wide. The game's own upgrade screen shows what the next level brings.

![In game: the Base Level 24 screen lists the next bonuses (range, chest slots, Palbox boxes, torch time, structure HP, Pal EXP), the base is upgraded, and Base Level 25 appears over the base.](https://raw.githubusercontent.com/leloraxe/Growing-Grounds/cfae176f2754af9a8993ae77dc3b441d3d5daf92/assets/showcase/refresh/growing-grounds-base-upgrade.gif)

## Roomier chests

From base level 11, every chest, Feed Box and Cold Food Box in your base gets one more slot per level, up to 25 extra. A slot in use is never taken away.

![In game: an empty Metal Chest in a level 19 base, 24 slots and 10 more, with "+10 slots" in its title bar.](https://raw.githubusercontent.com/leloraxe/Growing-Grounds/cfae176f2754af9a8993ae77dc3b441d3d5daf92/assets/showcase/growing-grounds-chest-empty.png)

## Smart chests

A base chest remembers every kind of item it has held, even once a build, a workbench or the lab has used it up. Quick-sort your inventory in the base (**R** in the inventory, **Easy Bulk Storage**, **Stow**) and those items go back to the chest that remembers them, even an empty one at the far end of the base. A chest follows its filter: it only remembers what its filter lets in, and forgets an item when you take the last of it out by hand or set the filter to shut it out. Your exclusion list is kept; eggs, weapons and armour stay with you, and a chest locked by another player or by a password, or closed to your guild role, is never filled. Turn it off with **Chests remember their items** in Mod Settings.

## More Palbox boxes

Your Palbox starts at 32 boxes and gains boxes with your base's level, up to 64. Boxes with Pals in them are kept.

![In game: the Palbox open on Box 50, past the game's 32 boxes, with the base's Pals below.](https://raw.githubusercontent.com/leloraxe/Growing-Grounds/cfae176f2754af9a8993ae77dc3b441d3d5daf92/assets/showcase/growing-grounds-beta-palbox.png)

## Torches that last

From base level 6, torches in your base burn a little longer at every upgrade, up to 4.5 times as long.

![In game: the Base Level Reward list, with Torch Burn Time going up at the next level.](https://raw.githubusercontent.com/leloraxe/Growing-Grounds/cfae176f2754af9a8993ae77dc3b441d3d5daf92/assets/showcase/growing-grounds-torch-rewards.png)

## Walls that hold

From base level 6, everything you build in your base gets more HP at every upgrade, up to 4.5 times. A damaged piece keeps its share of HP.

## Pals that learn on the job

From base level 11, the Pals working at your base earn more EXP, up to +150%. Only base Pals: never you, never your party.

![In game: the Base Level Reward list at level 24: Base Pal EXP, range, chest slots, Palbox boxes, torch time and structure health, each with its next value.](https://raw.githubusercontent.com/leloraxe/Growing-Grounds/cfae176f2754af9a8993ae77dc3b441d3d5daf92/assets/showcase/growing-grounds-grid-24.png)

## A Monitoring Stand with rules

At the Monitoring Stand, give your base break hours and split your Pals into break groups, so the work never stops all at once. From the High Quality stand, Pals with low SAN take a rest. You also choose which wild Pals your base fights; raids are always fought.

![In game: the Monitoring Stand with the base's rules beside the work paces: wild Pal level to fight from, Lucky Pals, rest below SAN, and the work hours of group A with a break at 12 and 13, while the base list shows Pals on a short break.](https://raw.githubusercontent.com/leloraxe/Growing-Grounds/cfae176f2754af9a8993ae77dc3b441d3d5daf92/assets/showcase/refresh/growing-grounds-stand-panel.png)

![In game: the Monitoring Stand's list of base Pals, each with its break group letter at the end of its row.](https://raw.githubusercontent.com/leloraxe/Growing-Grounds/cfae176f2754af9a8993ae77dc3b441d3d5daf92/assets/showcase/refresh/growing-grounds-stand-pals.png)

## Base card

In a base, the base panel reads as one card in the game's own look. Under Base Info come the game's missions, then **Needs you** names the Pals that are sick, injured, hungry or low on SAN, each with its picture, worst first. **Base timers** counts down eggs hatching, workbench queues and expeditions, soonest first, with the game's own times, and **Pal Work Mode** shows how many Pals work, idle and sleep. Away from your base the timers sit under the quest tracker. It only reads what your game already knows; each player can turn it off in Mod Settings.

![In game, left: the base card with the missions under "Base Info", "Needs you" (three Pals with their pictures: two injured, one low on SAN), "Base timers" (Egg ×10, Ready) and "Pal Work Mode" (Working 5, Idle 4). Right, away from the base: the timers alone under the quest tracker.](https://raw.githubusercontent.com/leloraxe/Growing-Grounds/cfae176f2754af9a8993ae77dc3b441d3d5daf92/assets/showcase/base-card.png)

## More working Pals

The game stops at 50 working Pals in a base. With Growing Grounds, the game's own working-Pals slider in World Settings goes up to 150 (on a dedicated server, **BaseCampWorkerMaxNum** in PalWorldSettings.ini, with the mod on the server). Nothing changes until you raise it yourself; how many Pals a base then takes still grows with its level. **Keep the mod installed in a world set above 50:** loaded without it, the game counts 50 again and removes the Pals above its count when a player walks into the base.

## Crowded bases

A base full of Pals slows the game down, because the game updates every Pal within 50 m at full rate, even the ones behind you. While you stand in a base, Growing Grounds eases the Pals outside your camera's view: they move and update less often, and take their full rate back as they come into view. Nothing in view is updated less often than the game does, a Pal hidden by a wall in front of you included. **Ease Pals out of view** in Mod Settings is a slider from 0 to 10: it starts at 3, each step eases a little more, and **0 turns it off** and gives the game's own behaviour back. It is a choice of your own machine; it is off on a dedicated server and where you host other players. Tell us what it changes in your base: how many Pals, and your frame rate before and after.

## Base colours

Research one of 17 colours at the end of a lab tree; it takes a Pal with work level 8 in that tree's work. Then open Base Upgrade at your Palbox: a card beside it paints the Palbox and your base's border, for every player to see. The game's teal, Plum and Rose are always free. The lab itself takes each work's colour too, its Lv.8 band included.

![In game: the card beside the base menu: the colour swatches, colours not yet researched greyed with a lock, then the glyph grid and the glyph's size, height, brightness and Faces you.](https://raw.githubusercontent.com/leloraxe/Growing-Grounds/cfae176f2754af9a8993ae77dc3b441d3d5daf92/assets/showcase/glance/base-look-card.jpg)

## A sphere in the dock

Throw a Pal Sphere at your own Palbox and it takes the place of the sphere in the dock, for every player to see. The sphere is used up. Pick the docking effect you like in Mod Settings.

![In game: a Pal sphere is thrown at the Palbox and docks with a burst, then a close-up of the dock as green, yellow and red spheres click in.](https://raw.githubusercontent.com/leloraxe/Growing-Grounds/cfae176f2754af9a8993ae77dc3b441d3d5daf92/assets/showcase/refresh/growing-grounds-dock-spheres.gif)

## Base glyphs

A glowing sign hangs over your Palbox in your base's colour, so you know where your base is from far away. Your guild earns glyphs by deeds: the camp, star, leaf, heart and bolt are free, the guild knot comes with a second member or a second base, each tower boss you beat gives its crest, each solo arena rank its own, and many more deeds open one each, from finding a cave to beating an alpha at night. At your Palbox, pick the glyph, its size (10 to 30 m), its height (10 to 80 m), its brightness, its opacity, and whether it faces you or turns slowly; every player sees it. Up close it fades, so it never blocks your view.

![In game: from far away, a yellow glyph marks the base over the trees; the view flies in and stops with the whole glyph in frame.](https://raw.githubusercontent.com/leloraxe/Growing-Grounds/cfae176f2754af9a8993ae77dc3b441d3d5daf92/assets/showcase/glance/glyph-fly.gif)

## An upgrade you can see

When your base levels up, a wave of light runs over the ground from the Palbox to the edge, the border steps out to its new size, and a glow rises. Placing a Palbox sends one pulse to its edge too. Each player can turn these effects off in Mod Settings.

## Your world, your rules

Every number above is a default. Change it in World Settings, even the base level each bonus starts at, or in config.lua on a dedicated server. Everything else, colours and glyphs included, is in Settings, Mod Settings, Growing Grounds: what only you see, and the rules of the worlds you host.

![The game's World Settings list with Growing Grounds' rows: range bonus per base upgrade, maximum range bonus, bonus chest slots, Palbox boxes, then more rows fading out.](https://raw.githubusercontent.com/leloraxe/Growing-Grounds/cfae176f2754af9a8993ae77dc3b441d3d5daf92/assets/showcase/refresh/growing-grounds-settings-list.png)

## Getting started

Install it on the server or host and on every player's game, with a UE4SS loader for Palworld. Use the same version everywhere. When updating, keep your config.lua and world-settings files, and on the server stand-state.txt, base-look.txt, base-glyph.txt and dock-sphere.txt; a world set up before 0.2.5 keeps its chest and Pal EXP rules. Made for Palworld 1.1 and tested on Linux through Proton. Playing on Windows? A quick comment saying it works (or not) helps everyone.

[Installation](https://github.com/leloraxe/Growing-Grounds/blob/main/INSTALL.txt) · [Known issues](https://github.com/leloraxe/Growing-Grounds#testing-and-current-limits)

## Going back to the game's sizes

If you enabled Field Research, restore the world and mod folders you saved before enabling it. The size reset does not remove Field Labs or convert research. The steps below apply to worlds that kept Field Research off. Before removing the mod, set resetToVanilla = true in the server's config.lua, restart and load the world. Bases, chests and feed boxes go back to the game's sizes: items in a chest's extra slots move down into its free slots, and a chest too full to shrink is named in the server's UE4SS.log until you empty it. Each player then joins and moves their Pals out of the boxes past the 32nd; the mod never moves or deletes a Pal, and a player who is offline keeps those boxes until they join. Once the log says "reset complete" for the chests and "Palbox reset complete", save, then remove the mod from the server and every game. In a world set above 50 working Pals, first take the extra Pals of each base back into the Palbox and lower the game's working-Pals setting to 50 or less: without the mod the game counts 50 again and removes the Pals above its count. Apart from those working Pals, nothing is lost without the reset: chests keep their extra slots and what is in them, and a Pal left past box 32 stays in the save, beyond the game's 32 boxes, until the mod is back (tried in a solo world). A colour researched in the lab is lost without the mod. INSTALL.txt has every step.

## More from LeLorax

- [Palished · QoL Fixes (Missed Spheres Return and Ammo Slot)](https://www.curseforge.com/palworld/lua-code-mods/palished): small fixes Palworld should have shipped with.
- [Beryl · LOD Optimization for Performance](https://www.curseforge.com/palworld/lua-code-mods/beryl-lod-optimisation): lighter trees, cliffs and mountains in the distance.
- [Reprisal · Boss Raids](https://www.curseforge.com/palworld/lua-code-mods/reprisal-boss-raids): raids on your base can bring a boss.

## Share your experience

We'd love to see what you build! Share your base, leave a comment, or [report a bug](https://www.curseforge.com/palworld/lua-code-mods/growing-grounds) here or on [GitHub](https://github.com/leloraxe/Growing-Grounds/issues) so we can investigate.

Made with OpenAI Codex and Claude under LeLorax's direction. Unofficial Palworld mod. Free to use; reuploads, published modifications and reuse require permission.
