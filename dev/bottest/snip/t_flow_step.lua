-- t_flow_step.lua (dev test, instant): a friend's story step behind ours is dropped, never jumped back to
-- (coop8_story.lua coop8_story_step_action; playtest 2026-11-30 20:10:41: the friend's "c02_1_Main 550" arrived as the
-- owner's game reached 700 by itself, and the owner's story was put back on 550 - the cellar scene's two lycans came
-- out 10 ms later, outside their scene, and the cellar scene had none).
local f = coop8_story_step_action
if not f then return "FAIL: coop8_story_step_action missing" end
-- ahead (their node found going on from ours), behind (ours found going on from theirs), ours, theirs, want
local CASES = {
    { true, false, "500", "550", "push", "the friend is ahead" },
    { false, true, "700", "550", "drop", "we passed the friend's node on our own (the 20:10:41 case)" },
    { false, false, "700", "550", "drop", "behind by number, the chain not readable" },
    { false, false, "300", "9000", "jump", "far ahead, not found within the walk" },
    { false, false, "gone", "550", "drop", "our node isn't a number, theirs not on our chain: not provably forward" },
    { false, false, "550", "550b", "drop", "theirs isn't a number" },
    { false, true, "Start", "End", "drop", "behind on the chain, names not numbers" },
    -- (audit 2026-12-18, B12) the 5th: is theirs a node of our flow's tree at all (nil: couldn't read)
    { false, false, "300", "9000", "drop", "far ahead by number, but no such node in our tree", false },
    { false, false, "300", "9000", "jump", "far ahead, the node is in our tree", true },
    { true, false, "500", "550", "push", "found going on (so it exists)", nil },
}
local bad = {}
for _, c in ipairs(CASES) do
    local got = f(c[1], c[2], c[3], c[4], c[7])
    if got ~= c[5] then bad[#bad + 1] = string.format("%s: %s, want %s", c[6], tostring(got), c[5]) end
end
return (#bad == 0 and "PASS " or "FAIL ") .. string.format("%d cases; wrong: %s", #CASES, #bad == 0 and "none" or table.concat(bad, "; "))
