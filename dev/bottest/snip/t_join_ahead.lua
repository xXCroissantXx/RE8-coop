-- t_join_ahead.lua (dev test): a joiner that was AHEAD of the host (its save in a later chapter: "Load a save from
-- there to play together") and then loaded a save from the host's chapter goes on with the join (asks for everything
-- again, catches up, ends) instead of staying "ahead" for good with everything it sends held back (bot A 2026-11-29:
-- phase "ahead" for 1.5 h after loading a Chapter2_1 save; the friend saw no knife and no crests). Needs the
-- friend's game connected (the join only runs while the friend is there).
local J = coop8_join_state
local mine = coop8_current_chapter and coop8_current_chapter()
if not mine then return "SKIP: no chapter here yet" end
if not (coop8_friend_pos and coop8_friend_pos(os.clock())) then return "SKIP: needs the friend's game connected" end
J.role, J.phase, J.host_chapter, J.t = "joiner", "ahead", mine, os.clock()
local ME = { t0 = os.clock() }
TJA = ME
re.on_frame(function()
    if TJA ~= ME or ME.result then return end
    if os.clock() - ME.t0 < 3 then return end
    ME.result = ((J.phase ~= "ahead") and "PASS" or "FAIL") .. " joiner that was ahead, now in the host's chapter (" .. mine ..
        "): phase " .. tostring(J.phase) .. ", role " .. tostring(J.role) .. " (want on past 'ahead')"
end)
return "running 3 s"
