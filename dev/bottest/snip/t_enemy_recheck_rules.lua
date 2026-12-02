-- t_enemy_recheck_rules.lua (dev test, pure): after our Restart (our world back at its last checkpoint), each enemy we
-- had told the friend was killed or finished ("ekill" / "edone") is looked at again in our new world. The friend kept
-- those (eworld retry); one our Restart brought back - its spawn point not finished here any more - is taken back
-- ("eundo <id>"), one still finished stands (review 2026-12-02: a Restart made the friend forget kills made before the
-- checkpoint, and that lycan came out alive in their game only).
-- Steady = settled and the friend's story steps all taken here: after a Restart our story catches up with the
-- friend's, and those steps finish spawn points again for 15 s and more (bot B 2026-12-02: 20 finished at the load, 88
-- seventeen seconds after it had settled; a 2 s look took back 41, kills before the checkpoint among them).
--   coop8_enemies_recheck(r, steady, here, finished, now)   r = { t = our Restart, nc = (kept by it) }
--     "wait" (not steady, its spawn point not loaded here, or not finished for less than 10 s) / "keep" (finished
--     here) / "undo" (not finished for 10 s, steady) / "drop" (not seen in 10 minutes: left as it is)
local f = coop8_enemies_recheck
if not f then return "FAIL coop8_enemies_recheck missing" end
local out, bad = {}, 0
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = string.format("%s %s: %s (want %s)", got == want and "PASS" or "FAIL", what, tostring(got), tostring(want))
end
local r = { t = 100 }
check("loading, or the friend's story steps still coming", f(r, false, true, false, 101), "wait")
check("its spawn point not loaded here", f(r, true, false, false, 102), "wait")
check("finished here: the kill stands", f({ t = 100 }, true, true, true, 110), "keep")
r = { t = 100 }
check("not finished, first look", f(r, true, true, false, 110), "wait")
check("not finished, 5 s on", f(r, true, true, false, 115), "wait")
check("not finished for 10 s: our Restart brought it back", f(r, true, true, false, 120.1), "undo")
r = { t = 100 }
f(r, true, true, false, 110)
check("not finished, then a story step of the friend's", f(r, false, true, false, 111), "wait")
check("steady again: the 10 s start over", f(r, true, true, false, 112.5), "wait")
check("... and run out", f(r, true, true, false, 122.6), "undo")
r = { t = 100 }
f(r, true, true, false, 110)
check("finished meanwhile (caught up, or killed again)", f(r, true, true, true, 113), "keep")
check("not seen for 10 minutes", f({ t = 100 }, true, false, false, 701), "drop")
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
