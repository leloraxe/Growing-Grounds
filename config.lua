return {
    -- Every line below the six bonuses (range, chests, Palbox, torches, Pal EXP, structures) is also a row of Settings >
    -- Mod Settings > Growing Grounds, which writes this file (PK, 16 Dec 2026). A dedicated server has no Settings
    -- window: it reads this file only. The way back (resetToVanilla) is here only.
    -- The six bonuses: host/server defaults. Local worlds can override these in World Settings.
    -- Independent radius gain per base upgrade (0..20%; default 4).
    -- Zero disables range growth without changing the cap below.
    growthPercentPerLevel = 4,
    -- Maximum radius BONUS (0..300%; default 100). +100% doubles the radius.
    -- Growth stops at this cap; a low per-level gain may not reach it at level 35.
    -- Whole-percent rewards. Legacy maxRangePercent totals remain supported.
    maxRangeBonusPercent = 100,
    -- Bonus chest slots at the last base level (0..50; default 25; 0 = off), for every chest and
    -- feed box of a base. Nothing up to the start level below, then an even climb to this at level 35:
    -- with 25 from level 10, +1 slot per level from level 11 (5 at level 15, 25 at level 35).
    maxChestBonusSlots = 25,
    -- Base level where the chest slots begin (1..34; default 10). 1 gives the 0.2.4 rule (from level 2).
    -- A config.lua without this line (0.2.4 or older, kept on update) keeps its old rule: from level 1,
    -- caps in steps of 6. Add the line to choose a start level. The same holds for every start level
    -- below: a line you do not have keeps that bonus's old rule, from level 1.
    chestStartLevel = 10,
    -- TOTAL regular Palbox boxes, not extra boxes or Global Palbox storage.
    -- Both settings: 1..96. Start cannot exceed maximum (it is lowered if needed).
    -- Spread whole boxes across all base levels, reaching the total cap at the last.
    -- Defaults: 32 at level 1 -> 64 at level 35. Example: start 1, maximum 16.
    -- Set both equal for a fixed capacity. Occupied/locked/open boxes are kept.
    -- Legacy maxPalboxBonusPages is read as 32 + bonus when no total cap is set.
    startingPalboxBoxes = 32,
    maxPalboxBoxes = 64,
    -- Base level where the extra Palbox boxes begin (1..34; default 1). Up to this level the Palbox keeps
    -- its starting boxes; from the next level the boxes climb evenly to the maximum at the last base level.
    -- 1 is the rule of 0.2.4: the climb starts at level 2.
    palboxStartLevel = 1,
    -- Torch burn-time bonus at the last base level (0..1000%; default 350; 0 = off).
    -- Any whole percent here; the World Settings slider moves in steps of 10.
    -- Torches inside a base burn longer: nothing up to the start level below, then an even climb to
    -- the cap at level 35 (burn time x4.5 with 350).
    maxTorchBonusPercent = 350,
    -- Base level where the torch bonus begins (1..34; default 5). Nothing up to this level, then an even
    -- climb: with 350 from level 5, about +11.7% per level from level 6, +350% at level 35. 1 gives the
    -- rule of 0.2.4 (+10% at level 1, then +10% per level).
    torchStartLevel = 5,
    -- EXP bonus of the Pals working at a base, at the last base level (0..350%; default 150; 0 = off).
    -- Any whole percent here; the World Settings slider moves in steps of 5.
    -- Nothing up to the start level below, then an even climb: with 150 from level 10,
    -- +6% per level from level 11, +150% at level 35.
    -- Only the Pals assigned to a base: never the player, never the Pals in the party.
    maxPalExpBonusPercent = 150,
    -- Base level where the Pal EXP bonus begins (1..34; default 10).
    palExpStartLevel = 10,
    -- Extra HP of the structures of a base at the last base level (0..1000%; default 350; 0 = off).
    -- Any whole percent here; the World Settings slider moves in steps of 10.
    -- Nothing up to the start level below, then an even climb to the cap at level 35 (HP x4.5 with 350).
    -- Damage keeps its share: a structure at half HP stays at half HP when the bonus changes.
    maxStructureHealthBonusPercent = 350,
    -- Base level where the structure health bonus begins (1..34; default 5). Nothing up to this level, then
    -- an even climb to the cap at level 35. 1 gives the rule of 0.2.4 (+10% per level from level 1).
    structureStartLevel = 5,
    -- Monitoring Stand (server; the four single values are also rows of the tab's "Monitoring Stand", marked "(host)"; the hour lists are
    -- set at each stand). Base Pals obey their stand. The values below are the SERVER'S DEFAULTS:
    -- players set each base at its stand, the server keeps that per base, and a value a player set for a
    -- base wins over the one here. A setting nobody has changed at a base uses these. Every default below keeps the
    -- game's own behaviour, apart from the SAN rest, which starts at 30 (the game's own SAN warning).
    -- Every stand: base Pals leave wild Pals under this level alone (1..99; default 1 = fight every one).
    -- A raid is always fought, and so is any wild Pal at or over this level, or any other foe.
    standMinFightLevel = 1,
    -- Every stand: true makes base Pals leave Lucky Pals alone, so you can catch them.
    -- Default false: they attack them, as in the game.
    standIgnoreLuckyPals = false,
    -- Every stand: break hours of the whole base, game clock, 1..24. Hour H covers H:00 to H+1:00 and
    -- 24 is midnight to 1:00. During a break every work type of the base's Pals is off: they idle,
    -- eat and rest on their own. Example: {12, 13} for a break from noon to 2:00 pm. Default: none.
    standBreakHours = {},
    -- Iron stand and up: a Pal under this SAN stops working until it is back to this + 30
    -- (0..95; default 30, the game's own SAN warning; 0 = off).
    standRestSanity = 30,
    -- Every stand: a hungry Pal eats until this share of its stomach is full, then goes back to work
    -- (50..95; default 50 = the game's own rule: a meal ends at half the stomach and at least 80 points, or
    -- after 10 items). A share above 50 raises that end; 50 or less changes nothing.
    standEatFill = 50,
    -- Break hours per group, so the base never stops all at once. Groups by stand: A to C at the
    -- Monitoring Stand, A to D at the High Quality one, A to F at the Ancient one. Players put each Pal
    -- in a group in the stand's menu (last column); a new Pal is in group A. Example: A = {3}, B = {4}.
    standGroupBreakHours = {A = {}, B = {}, C = {}, D = {}, E = {}, F = {}},
    -- Base colours (server and every player; the tab's "Base colours (host)", in its part "Base colours and glyphs"; a World Settings row
    -- until 16 Dec 2026, a world's saved line of it read no more). Each colour is a research at the end of a lab tree; once a
    -- guild has it, any of its bases can wear it (a card beside the base menu): Palbox glow, boundary and level-up glow.
    -- false adds no research to the lab and shows every base in the game's own teal. The lab keeps a finished
    -- colour only while the mod runs: saved once without it, the research is gone.
    baseColors = true,
    -- Colour research (the tab's "Colour research"; a World Settings row until 16 Dec 2026). The host's value decides for its
    -- worlds, a dedicated server's for its own. true: each colour is a research at the end of a lab tree, as above.
    -- false: every colour is free to pick on the colour card and the 17 colour researches are not in the lab (Plum and Rose
    -- are free either way). The lab is read when a world loads, so a change takes effect from the next load; the rows
    -- leave the lab (the game drops what it no longer knows) and a colour research in progress is forgotten at the next
    -- save; the colours a guild finished come back when it is on again (color-costs.txt beside this file keeps them). A
    -- guest keeps it as its server has it.
    -- Needs baseColors.
    colorResearch = true,
    -- Dock spheres (server and every player). A guild member throws a Pal sphere at their own Palbox: it is used up and
    -- every player sees that sphere in the dock. false shows the game's own dock sphere everywhere.
    dockSpheres = true,
    -- Base glyphs (server and every player; the tab's "Base glyphs"; a World Settings row until 16 Dec 2026). A picture hangs over each base's Palbox, tinted with the base's colour, its size, height, brightness and
    -- facing set in the colour card (the base's own, seen by everyone); a guild earns glyphs by deeds (a second player, a tower
    -- boss, a solo arena rank) and each base picks one there.
    -- false: no glyphs, no records, none drawn. Needs baseColors.
    baseGlyphs = true,
    -- To uninstall cleanly: set true on the SERVER, restart, load the world,
    -- wait for the chest reset in UE4SS.log; every player must also empty their
    -- bonus Palbox boxes and recover the native box count. See INSTALL.txt.
    -- Save, then remove the mod.
    resetToVanilla = false,
    -- Monitoring Stand, what YOU see (also in Settings > Mod Settings > Growing Grounds; a line you do not have means true).
    -- The panel with the base's settings on the stand's screen. false: the game's own screen (the base's settings still apply).
    standPanel = true,
    -- The break feature on your screen: the work menu's group column and the stand panel's work hours.
    -- false: neither shows (the base's hours and groups still apply).
    standBreaks = true,
    -- Presentation only. Master switch for the whole celebration: Palbox wave,
    -- brief boundary bounce and rising glow. false turns all of it off.
    upgradeAnimation = true,
    -- Glow effects: one rising terrain-shaped contour with a soft trailing glow.
    -- false turns them off, and the wave below with them; the bounce stays.
    upgradeRibbon = true,
    -- Blue terrain-following pulse from the Palbox before the boundary bounce.
    -- Needs upgradeRibbon = true.
    upgradeWave = true,
    -- Height in centimetres above the sampled terrain profile (kept within 100..2000).
    upgradeEffectHeight = 600,
    -- One blue ground pulse from a Palbox you just placed to its boundary, over the terrain.
    -- Independent of the upgrade options above.
    placementPulse = true,
    -- The effect when a Pal sphere docks, what YOU see (each player's own choice, on your own machine; also in Settings >
    -- Mod Settings > Growing Grounds). Four values: 'catch' = the effect of a finished catch (default), 'close' = the catch
    -- sparkles, 'sparkles' = golden sparkles, 'off' = none. Any other word, or no line, means 'catch'.
    dockEffect = 'catch',
    -- Base looks, what YOU see (each player's own choice, on your own machine; also in Settings > Mod Settings > Growing Grounds >
    -- Base colours and glyphs, Research lab, Chests; a line you do not have means true). Display only: they never stop this machine from serving what the server
    -- or a guest asks of it. The size, height, brightness and facing of a glyph are the BASE's: set at its Palbox, seen by all.
    -- false: every Palbox in the game's own teal on your machine (the colour card still sets the base's colour).
    showBaseColors = true,
    -- false: no base glyph drawn on your machine.
    showBaseGlyphs = true,
    -- false: a chest's screen does not say how many slots its base level added ("+10 slots"), on your machine.
    chestLabel = true,
    -- false: base chests do not remember what they held (on: a chest remembers every kind of item it has held, even used
    -- up by a build, a workbench or the lab; quick-sorting your inventory at the base sends those items back to it; taking
    -- the last of an item out by hand, or the chest's filter shutting it out, makes it forget). Where the world is hosted.
    chestMemory = true,
    -- false: the colour card does not say when the server runs another Growing Grounds version than yours.
    versionWarning = true,
    -- false: the research lab in the game's gold (on: each tree, its levels, nodes, lines, texts and background in its work's
    -- colour, the research bar in the colour of what is being researched; the Lv.8 band of the colours too).
    researchColors = true,
    -- Experimental Field Research Lab and Ascension. Enable on the host and every player before loading a test world.
    -- Restart every machine. Use a copy. Loading and saving with definitions removed can lose placed labs and research progress.
    ascension = false,
    -- false: the lab's background pattern stands still (on: it drifts slowly and follows the scroll).
    researchParallax = true,
    -- Base care: three game bugs at a base, fixed (moved from Palished; a line you do not have means true). While Palished
    -- or Palatable runs one of them in the same Mods folder, Growing Grounds leaves it to that mod (its log says so).
    -- false: a Pal that falls asleep before reaching its bed is left where it sleeps (on: laid on its bed). Where the world
    -- is hosted: the server's config.lua decides on a dedicated server.
    bedSnap = true,
    -- false: a base Pal stuck under a floor, under the map or in the pile at the Palbox is left there (on: put back on the
    -- ground). Where the world is hosted.
    stuckPals = true,
    -- false: the base panel counts beds for every Pal (on: Pals that never sleep, Insomnia and Dark Pals, need no bed).
    -- On your machine. The three take effect from the game's next start.
    bedCount = true,
    -- false: the game's own base panel, and no base timers (on: the base panel in one style, with the base's Pals that need
    -- you, the timers of eggs, workbench queues and expeditions, and how many Pals work; outside a base the timers sit
    -- under the quest tracker). On your machine.
    basePanel = true,
    -- Crowd relief, a whole number from 0 to 10 (default 3; 0 = off, the game's own values). While you stand in a base,
    -- the Pals outside your camera's view (behind you) are updated less often, more so at each step, which raises the
    -- frame rate in a crowded base; nothing in the camera's view is updated less often than the game does, a Pal hidden
    -- by a wall in front of you included. On your machine. Not where you host other players, nor on a dedicated server.
    crowdRelief = 3,
    -- Experimental base shapes. Host settings. Restart after changing them.
    baseShapes = false,
    -- circle, square, hexagon, octagon, pentagon, triangle, rounded, rectangle, oval or capsule.
    baseShapeDefault = 'circle',
    -- Allow each base to choose its own shape at the Palbox.
    baseShapePerBase = true,
    -- equal keeps the area, enclose covers the original circle, inside fits within it.
    baseShapeSizing = 'equal',
    -- Gold Coins from the player's inventory per shape edit (0 = free, up to 1,000,000).
    -- Preview, cancel and rotation alone are free. Restart after changing this price.
    baseShapePrice = 1000,
}
