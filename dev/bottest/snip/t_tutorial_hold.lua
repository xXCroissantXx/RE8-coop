-- t_tutorial_hold.lua (dev test, instant): the knife tutorial's crate stays each game's own, and an inventory the game
-- holds shut is let go once the hold has lasted long enough in plain play.
-- Playtest 2026-12-05: the friend picked up the knife; 6 s later the owner broke the tutorial crate
-- (sm83_015_Tutorial@-2.5,-44.5,159.6) and the mod broke the friend's copy by its box, not by the friend's knife. The
-- friend's inventory never opened again, even after loads: the tutorial waits for a knife hit on a crate that is gone
-- (saved broken), holding the player's inventory restraint (app.PlayerCoreBase restrainInventoryCounter / its lock).
local bad = {}
local function expect(ok, why) if not ok then bad[#bad + 1] = why end end
local function call(f, ...)
    local ok, r = pcall(f, ...)
    if not ok then bad[#bad + 1] = tostring(r) return nil end
    return r
end
-- the crate: never sent, never broken for the friend
expect(call(coop8_gimmicks_crate_shared, "sm83_015_Tutorial@-2.5,-44.5,159.6") == false, "the tutorial crate is shared")
expect(call(coop8_gimmicks_crate_shared, "sm83_015@58.1,-34.4,131.2") == true, "a plain crate isn't shared")
-- the hold: coop8_items_inv_hold_due(H, now, held, plain, ok) - true once, when to let it go
local H = {}
local function due(now, held, plain, ok) return call(coop8_items_inv_hold_due, H, now, held, plain, ok) end
expect(due(0, true, true, true) == false, "let go at once")
expect(due(10, true, true, true) == false, "let go after 10 s")
expect(due(20.5, true, true, true) == true, "not let go after 20.5 s of plain play")
expect(due(21, true, true, true) == false, "let go twice in one hold")
expect(due(22, false, true, true) == false, "let go with no hold")
expect(due(23, true, true, true) == false, "a new hold let go at once")
expect(due(30, true, false, true) == false, "let go outside plain play")
expect(due(31, true, true, true) == false, "time outside plain play counted (31)")
expect(due(50, true, true, true) == false, "time outside plain play counted (50)")
expect(due(51.5, true, true, true) == true, "the new hold not let go after 20 s of plain play")
H = {}
expect(due(0, true, true, false) == false and due(30, true, true, false) == false, "let go where it isn't ours to (no knife, not the village)")
-- the live reading
local okr, n, lock = pcall(coop8_items_inv_hold_state)
expect(okr and type(n) == "number" and type(lock) == "boolean", "no reading of the player's hold: " .. tostring(n) .. " " .. tostring(lock))
return #bad == 0 and ("PASS (hold now " .. tostring(n) .. "/" .. tostring(lock) .. ")") or ("FAIL " .. table.concat(bad, "; "))
