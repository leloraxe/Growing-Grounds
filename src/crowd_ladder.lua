-- Crowd relief, the pure part (no engine): the importance values at slider position s, from the game's own values.
--   game = {near = cm, far = cm, maps = {Kind = {[tier] = seconds}}}   (read live, never assumed)
--   s    = 0..1 ; 0 is the game exactly (returns nil: nothing to write), 1 the strongest relief.
-- Tiers: 3 Near, 4 Mid in view, 5 Far in view, 6 Mid out of view, 7 Far out of view, 8 Farthest.
--
-- What the measurements of 19 Dec 2026 say (GROWING-GROUNDS.md, "Bases très peuplées"): the game's Near tier has no
-- "out of view" variant, so every Pal within 50 m runs at full rate even behind the player, and the part that costs is
-- the movement tick. The game's own "in view" tiers are what looks bad (at 25 fps their intervals stretch 2.4 times:
-- about 12 animation updates a second). So the relief touches only Pals outside the camera's view (the game's "out of
-- view" is the camera's frame alone: a Pal hidden by a wall in front of the player counts as in view, measured 19 Dec):
--   - the Near ring is pulled in (50 m -> 3 m) and the Mid ring ends where Near ended, so the game's own "in view /
--     out of view" split applies inside the old Near distance;
--   - in view, a Pal is never updated less often than the game does today at that distance: tier 4 takes the Near
--     values, tier 5 the Mid ones. With two ring distances only, tier 5 runs from the old Near distance to Farthest,
--     so past the old Far distance (100 m) a Pal in view gets the Mid values where the game gives it its Far ones, and
--     an unseen Pal's AI the Mid ones too (review of 20 Dec 2026; what that costs with a long open view is not measured);
--   - out of view, inside the old Near distance (tier 6): movement and logic ticks are eased with s; the animation tick
--     stays at full rate (it costs nothing unseen and makes the Pal animate on the very frame it comes into view) and
--     the AI tables keep the Near values, so a host's Pals think as fast as the game makes them;
--   - beyond it, out of view (tier 7): the game's own values, never lighter than tier 6.
-- Never touched: Near (3), Farthest (8) and the Farthest distance.
local Ladder = {}
Ladder.STEPS = 10          -- the slider's steps: s = step / STEPS
Ladder.DEFAULT = 3         -- PK, 19 Dec 2026: "raise the linear a bit by default, have the player configure it"
Ladder.RING = 300          -- cm: the full-rate ring at s = 1
Ladder.MOVEMENT = 1.5      -- s: the movement tick of an unseen Pal at s = 1
Ladder.LOOK = {'Mesh', 'Mesh_Update', 'Mesh_Evaluation', 'FlyMesh'}
Ladder.LOGIC = {'Actor', 'Action', 'Status', 'LookAt', 'VisualEffect', 'Shooter'}
Ladder.AI = {'Controller', 'AIAction', 'AISensor', 'PathFollowing'}
local function mix(a, b, s) return a * (1 - s) + b * s end
function Ladder.at(game, s)
    if type(s) ~= 'number' or s ~= s or s <= 0 then return nil end
    if s > 1 then s = 1 end
    local near = game.near
    if Ladder.RING < near then near = near * (Ladder.RING / near) ^ s end   -- geometric: each step removes the same share
    local out = {near = near, far = math.max(game.near, near), maps = {}}
    local function row(kind, six, seven)
        local g = game.maps[kind]
        if not g or g[3] == nil or g[4] == nil or g[6] == nil or g[7] == nil then return end
        local r = {[4] = g[3], [5] = g[4], [6] = six(g)}
        r[7] = seven and seven(g, r[6]) or math.max(g[7], r[6])
        out.maps[kind] = r
    end
    for _, kind in ipairs(Ladder.LOOK) do row(kind, function(g) return g[3] end) end
    for _, kind in ipairs(Ladder.AI) do row(kind, function(g) return g[3] end, function(g) return g[6] end) end
    for _, kind in ipairs(Ladder.LOGIC) do row(kind, function(g) return mix(g[3], math.max(g[3], g[6]), s) end) end
    row('Movement', function(g) return mix(g[3], math.max(g[3], Ladder.MOVEMENT), s) end)
    return out
end
return Ladder
