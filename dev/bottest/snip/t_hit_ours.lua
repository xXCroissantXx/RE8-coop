-- t_hit_ours.lua (dev test): a hit of our player's counts as our attack on that very enemy, whatever made it (only gun shots did: with
-- the friend's damage landing on the same enemy, a cannon shot of our mech, a knife or a grenade was healed back; bots 2026-12-23).
local bad = {}
local function want(what, got, w) if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " not " .. tostring(w) end end
local O, A = coop8_enemies_hit_ours, coop8_enemies_attacked
if not (O and A) then return "FAIL coop8_enemies_hit_ours / _attacked missing" end
want("our player's", O(false, "pl1000"), true)
want("our mech's", O(false, "ri3100"), true)
want("the friend's, put on by the mod", O(true, "pl1000"), false)
want("another enemy's", O(false, "em1240_SpawnInfo"), false)
want("nobody's", O(false, nil), false)
want("our weapon's", O(false, "wp1010"), true)
want("a thing of the world's (it goes off in both games)", O(false, "sm41_012_Barrel"), false)
-- the bag or the pause menu open: nothing lands meanwhile, so none of its times runs on
local P, e = coop8_enemies_hold_times, { put_t = 10.0, target_t = 10.0, hit_ours_t = 9.9 }
if not P then bad[#bad + 1] = "coop8_enemies_hold_times missing" else
    P(e, 5.0) want("held: put on", e.put_t, 15.0) want("held: the value to reach", e.target_t, 15.0) want("held: our hit", e.hit_ours_t, 14.9) want("held: no kill", e.kill_t, nil)
end
want("a hit since the friend's began landing", A({ target = 5, target_t = 100, hit_ours_t = 100.2 }, -100, 100.4), true)
want("a hit before it", A({ target = 5, target_t = 100, hit_ours_t = 99 }, -100, 100.4), false)
want("a shot since then", A({ target = 5, target_t = 100 }, 100.1, 100.4), true)
want("none landing, hit just now", A({ hit_ours_t = 100 }, -100, 100.4), true)
want("none landing, long ago", A({ hit_ours_t = 99 }, -100, 100.4), false)
want("never", A({}, -100, 100.4), false)
return #bad == 0 and "PASS all" or ("FAIL " .. table.concat(bad, "; "))
