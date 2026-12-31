-- t_body_left.lua (dev only, no game): a copy's capsule left behind a wall or a door: brought along as our game takes the enemy over (coop8_enemies_body_left)
local F = coop8_enemies_body_left
if not F then return "FAIL no coop8_enemies_body_left" end
local bad, n = {}, 0
local function ok(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what end end
ok("with it: nothing to do", F({ gap = 0.01, y = -23 }), false)
ok("a small lag as it walks", F({ gap = 0.3, y = -23 }), false)
ok("behind the door (the baby, 1.2 m)", F({ gap = 1.2, y = -23 }), true)
ok("two rooms away (13.9 m)", F({ gap = 13.9, y = -23 }), true)
ok("no capsule read", F({ gap = nil, y = -23 }), false)
ok("parked in the pool: never lifted out", F({ gap = 60, y = -100 }), false)
ok("its capsule is in the pool, it isn't: as the game has it", F({ gap = 60, y = -23, cy = -100 }), false)
ok("dead", F({ gap = 3, y = -23, dead = true }), false)
ok("a scene or a grab moves it", F({ gap = 3, y = -23, held = true }), false)
return #bad == 0 and "PASS " .. n .. " checks" or "FAIL " .. table.concat(bad, "; ")
