![A base's range growing level by level: the boundary sweeps outward from the Palbox, from the native radius to the +100% cap.](../../assets/showcase/refresh/growing-grounds-range-anim.gif)

Give your base room to grow—and enjoy the moment it does. Every base upgrade brings more range, more chest slots, more Palbox boxes, longer-burning torches, more EXP for the Pals working there and more HP for what you build, with current and next values shown in the game's own menu.

## More room to build

Choose your gain per upgrade and maximum bonus independently. Defaults give +4% per upgrade, capped at +100%. Nearby bases can limit expansion. Each upgrade celebrates with the blue wave and rising glow.

## More room for supplies

Chests gain up to 25 bonus slots, one per base level from level 11 by default, and the Feed Box and Cold Food Box grow the same way. Choose the cap and the level it starts from. Guild Chests receive the bonus once for their shared inventory. Occupied extra slots stay until emptied when you lower the cap.

## More boxes for your Pals

Start with 32 boxes and grow to 64 total—or choose your own start and maximum, such as 1 → 16. By default the climb starts at level 2; choose the base level it starts from. Your guild's progression applies once; extra bases do not multiply it. Occupied, locked or open boxes are kept. Global Palbox storage is unchanged.

## Torches that last longer

Torches inside your base burn longer as it levels up: by default nothing up to level 5, then an even climb to +350% at level 35, so a torch lasts 4.5 times its native time. The Torch, Wall Torches, Candle Stand, Fire Stand and Fireplaces count; lamps and campfires do not. Set the bonus at the last level anywhere from 0 to +1000%, and the level it starts from; 0 turns it off. The server decides it, so update the server and every client together.

## Pals that learn on the job

The Pals working at a base earn more EXP as it levels up: by default +6% per base level from level 11, up to +150% at level 35, on top of what the game gives them for their work. EXP items give what the game gives, with no bonus. Set the bonus at the last level anywhere from 0 to +350%, and the level it starts from; 0 turns it off.

## Walls that hold

What you build inside a base gets more HP as it levels up: by default nothing up to level 5, then an even climb to +350% at level 35, so a structure has 4.5 times its native HP. A damaged structure keeps its share of health when its maximum grows. Set the bonus at the last level anywhere from 0 to +1000%, and the level it starts from; 0 turns it off.

## A base that takes breaks

Open the Monitoring Stand and set this base's rules beside its work paces: the wild Pal level it starts fighting from, whether it fights Lucky Pals, and the break hours of the whole base and of each break group. In the work menu, click a Pal's letter to move it to the next group: A to C at the Monitoring Stand, A to D at the High Quality one and A to F at the Ancient one, so the base never stops all at once. From the High Quality stand up, a Pal whose SAN falls under 30 stops working until it is back to 60; move that line anywhere from 0 (off) to 95, and it works again 30 above it (100 at most). A raid is always fought. Each base keeps its own settings on the server, and config.lua sets the defaults, the game's own behaviour apart from the SAN rest. Only players allowed to manage the base's Pals can change them in the panel, and the server takes a change only from the base's own guild. The stand is made for the mouse: a controller cannot reach the group column yet, and the panel has not been tried with one.

## Your world. Your pace.

Thirteen controls at the end of the game's custom World Settings: range gain and cap, chest slots and the level they start from, starting and maximum Palbox boxes and the level they start from, the torch bonus and the level it starts from, the Pal EXP bonus and the level it starts from, and the structure health bonus and the level it starts from. Dedicated servers use config.lua. The Monitoring Stand's settings are set at each stand. The server decides every bonus, so update the server and every client together.

## Getting started

Install on the host/server and on every client with a compatible Palworld UE4SS loader, and keep both sides on the same version. When updating, keep your config.lua and world-settings files: a world set up before 0.2.5 keeps its chest and Pal EXP rules. Coming from 0.2.0-beta? Follow the installation guide. Checked in game through Proton/Wine; native Windows and Palbox starts below 32 are not tested yet.

[Installation](https://github.com/leloraxe/Growing-Grounds/blob/main/INSTALL.txt) · [Compatibility and known issues](https://github.com/leloraxe/Growing-Grounds#testing-and-current-limits)

## Share your experience

We'd love to see what you build! Share your base, leave a comment, or [report a bug](https://www.curseforge.com/palworld/lua-code-mods/growing-grounds) here or on [GitHub](https://github.com/leloraxe/Growing-Grounds/issues) so we can investigate and improve Growing Grounds together.

Made with OpenAI Codex and Claude under LeLorax's direction. Unofficial Palworld mod. Free to use; reuploads, published modifications and reuse require permission.
