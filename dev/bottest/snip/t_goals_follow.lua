-- t_goals_follow.lua (bot test, review 2026-11-29 I6): whose objectives this game shows. A guest follows the host's;
-- a joiner only while it catches up in the host's chapter ("story"); behind / ahead / still waiting for the host's
-- chapter it keeps its own. Sets the join state for a moment and puts it back. Prints "TGF PASS" or "TGF FAIL: ...".
local J = coop8_join_state
local keep = { role = J.role, phase = J.phase }
local cases = {
    { "guest", nil, true }, { "joiner", "story", true },
    { "joiner", "behind", false }, { "joiner", "ahead", false }, { "joiner", "wait_chapter", false },
    { "host", nil, false }, { nil, nil, false },
}
local bad = {}
for _, c in ipairs(cases) do
    J.role, J.phase = c[1], c[2]
    local got = coop8_goals_following and coop8_goals_following()
    if (got == true) ~= c[3] then bad[#bad + 1] = tostring(c[1]) .. "/" .. tostring(c[2]) .. " -> " .. tostring(got) end
end
J.role, J.phase = keep.role, keep.phase
return #bad == 0 and "TGF PASS" or ("TGF FAIL: " .. table.concat(bad, ", "))
