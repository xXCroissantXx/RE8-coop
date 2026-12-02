-- t_snap_take.lua (dev test, instant): the friend's snapshots are taken newest only (review 2026-12-02). When the
-- friend's game starts sending us parts, a whole snapshot it sent just before can land after newer ones: taken, the
-- enemies and a held pose stepped back, and a second or more back their buffers started over. Dropped now; a clock
-- far behind ours is the friend's game started again, and its scripts reloaded count from seq 1 on the same clock.
if not coop8_snap_take then return "FAIL t_snap_take: no coop8_snap_take" end
local st, bad = {}, {}
local function want(seq, t, ok, what)
    if coop8_snap_take(st, seq, t) ~= ok then bad[#bad + 1] = what .. (ok and " dropped" or " taken") end
end
want(20, 100.0, true, "the first snapshot")
want(20, 100.0, false, "the same one again")
want(12, 99.4, false, "an older one, late")
want(19, 99.92, false, "the one just before, late")
want(21, 100.08, true, "the next one")
want(1, 30.0, true, "the first after the friend's game started again (clock 70 s back)")
want(2, 30.08, true, "the next one after that")
want(1, 31.0, true, "the first after the friend's scripts reloaded (seq back to 1, clock on)")
want(nil, 32.0, false, "one with no seq")
return #bad == 0 and "PASS t_snap_take" or ("FAIL t_snap_take: " .. table.concat(bad, "; "))
