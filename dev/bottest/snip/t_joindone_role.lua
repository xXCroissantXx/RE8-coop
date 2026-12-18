-- t_joindone_role.lua (dev test, audit 2026-12-18, D13): "joindone" (the friend's join is over) makes this game the host
-- only if it isn't the one following: a game that is the joiner / guest, or whose session made it the joiner, stays so
-- (both thinking themselves the joiner, the first "joindone" made one of them the host on its own).
local J, on = coop8_join_state, coop8_join_on_event
if not (J and on) then return "FAIL coop8_join_state / coop8_join_on_event missing" end
local keep = { role = J.role, phase = J.phase, forced = J.forced, apart = J.friend_apart }
local saykeep = coop8_join_say
local bad = {}
local function case(what, role, forced, want)
    J.role, J.forced, J.phase = role, forced, nil
    on("joindone")
    if J.role ~= want then bad[#bad + 1] = what .. ": " .. tostring(J.role) .. " (want " .. tostring(want) .. ")" end
end
case("no role yet", nil, nil, "host")
case("already host", "host", nil, "host")
case("forced host", nil, "host", "host")
case("guest", "guest", nil, "guest")
case("joiner", "joiner", nil, "joiner")
case("forced joiner, role not set yet", nil, "joiner", nil)
J.role, J.phase, J.forced, J.friend_apart = keep.role, keep.phase, keep.forced, keep.apart
return #bad == 0 and "PASS 6 cases" or ("FAIL " .. table.concat(bad, "; "))
