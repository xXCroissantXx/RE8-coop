-- t_part_restart.lua (dev test, pure: also `python dev/ruletest.py enemies t_part_restart`): a friend's Restart takes back how far they were up the
-- tower with Lady Dimitrescu, and that a finale was theirs (review 2026-12-24: their new fight, from its start, was copied over ours)
local E = coop8_enemies
if not (E and E.tracked) then return "FAIL no coop8_enemies.tracked" end
local bad = {}
for _, kind in ipairs({ "retry", "load", "new" }) do
    local e = { part = 2, part_theirs = { [1] = { n = 4, t = os.clock() } }, fin_theirs = 1 }
    E.tracked["t_part_restart"] = e
    if coop8_enemies_part_side(e.part, e.part_theirs, os.clock(), 0) ~= "theirs" then bad[#bad + 1] = "before " .. kind end
    local was = { E.friend_done, E.pending_done, E.done_copy, E.pending_kill, E.pending_spawn, E.spawn_retry, E.gave_up }
    for _, h in ipairs(coop8_event_handlers) do pcall(h, "eworld " .. kind, 1) end
    if coop8_enemies_part_side(e.part, e.part_theirs, os.clock(), 0) ~= "ours" then bad[#bad + 1] = kind .. ": still theirs" end
    if e.fin_theirs ~= nil then bad[#bad + 1] = kind .. ": her finale still theirs" end
    E.tracked["t_part_restart"] = nil
end
return #bad == 0 and "PASS all" or "FAIL " .. table.concat(bad, "; ")
