-- t_edrop.lua (dev test, pure; owner 2026-12-19: "sometimes an enemy would drop lei for my friend and then it would be
-- scrap for me can those match?" - each picks up their own copy). An enemy's drop is picked by the game for its own
-- player's bag (ItemSpawnInfoHolder.ChooseEnemyDrop), so the two games picked differently. The host's game picks; a
-- guest's game holds its own pick (with the friend there) and drops the host's item at its enemy's spot, or, with no
-- word from the host in EDROP_WAIT s (the enemy not out there), rolls its own after all.
--   coop8_items_edrop_hold(friend_here, host, allowed)   true: our pick is held
--   coop8_items_edrop_step(h, list, now)                  "host", index | "own" | "wait"
--     h: our held pick {x, y, z, t}; list: the host's drops {x, y, z, t, used}
local f, g = coop8_items_edrop_hold, coop8_items_edrop_step
if not (f and g) then return "FAIL coop8_items_edrop_hold / coop8_items_edrop_step missing" end
local bad, out = 0, {}
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = (got == want and "ok   " or "BAD  ") .. what .. ": " .. tostring(got)
end
check("guest, friend there", f(true, false, false), true)
check("host", f(true, true, false), false)
check("alone", f(false, false, false), false)
check("our own fallback roll", f(true, false, true), false)
local h = { x = 10, y = 0, z = 10, t = 100 }
local a, i = g(h, { { x = 50, y = 0, z = 50, t = 100 }, { x = 11, y = 0, z = 10.5, t = 99.6 } }, 100.2)
check("the host's drop at its enemy (1.1 m off)", a .. tostring(i), "host2")
a, i = g(h, { { x = 11, y = 0, z = 10.5, t = 99.6, used = true } }, 100.2)
check("one already used", a, "wait")
a = g(h, { { x = 30, y = 0, z = 10, t = 100 } }, 100.5)
check("another enemy's (20 m off)", a, "wait")
a = g(h, { { x = 10, y = 0, z = 10, t = 80 } }, 100.5)
check("an old one at the same spot (20 s before)", a, "wait")
a = g(h, {}, 103.5)
check("no word in 3.5 s", a, "own")
a, i = g({ x = 10, y = 0, z = 10, t = 100 }, { { x = 10.5, y = 0, z = 10, t = 102.5 } }, 102.6)
check("the host's came 2.5 s later, still held", a .. tostring(i), "host1")
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
