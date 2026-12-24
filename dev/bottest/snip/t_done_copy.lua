-- t_done_copy.lua (bot test, 2026-12-22): the friend's game says an enemy is finished ("edone") while it is awake here. Our copy
-- of theirs (their game runs it) finishes too: in Rose's doll house a doll that dropped dead for good in one game stood up
-- again in the other, on its own AI. One we run, one dying here, is left alone; one holding our player waits
-- till it lets go (review 2026-12-22: it was dropped, and stood up again). Pure.
local f = coop8_enemies_done_rule
if type(f) ~= "function" then return "FAIL coop8_enemies_done_rule missing" end
local bad = {}
for _, c in ipairs({
    { "asleep here", { awake = false }, "finish" },
    { "an animal", { awake = true, animal = true }, "finish" },
    { "awake, run here", { awake = true }, "leave" },
    { "awake, the friend's copy", { awake = true, copy = true }, "finish" },
    { "a copy already dead here (its body lies there)", { awake = true, copy = true, dead = true }, "leave" },
    { "Heisenberg, dead here (his body never goes by itself)", { awake = true, copy = true, dead = true, staged = true }, "finish" },
    { "a copy holding our player", { awake = true, copy = true, held = true }, "wait" },
}) do
    local got = f(c[2])
    if got ~= c[3] then bad[#bad + 1] = c[1] .. ": " .. tostring(got) end
end
return #bad == 0 and "PASS 6" or "FAIL " .. table.concat(bad, " | ")
