-- t_story_warp_rules.lua (dev test, pure): a story step that carries the player somewhere (the lift to the mansion, Rose's chapter 2-2,
-- node 50) isn't left before it has: coop8_story_warp_wait(age of the step here, its carrying trees { node, on }) -> wait?
local f = coop8_story_warp_wait
if not f then return "FAIL coop8_story_warp_wait missing" end
local out, bad = {}, 0
for _, c in ipairs({
    { "no carrying tree in this step", 0.1, {}, false },
    { "just come to the step, not started yet", 0.3, { { node = "", on = false } }, true },
    { "it never starts", 2.0, { { node = "", on = false } }, false },
    { "under way (traced: 1.0 s in, not moved yet)", 1.0, { { node = "new state 4A716698", on = true } }, true },
    { "under way, moved, fading in", 2.4, { { node = "new state B32FDBDD", on = true } }, true },
    { "over", 2.6, { { node = "End", on = false } }, false },
    { "over, still on", 2.6, { { node = "End", on = true } }, false },
    { "one over, one under way", 2.6, { { node = "End", on = false }, { node = "x", on = true } }, true },
    { "waits for something else for good", 12.5, { { node = "Check", on = true } }, false },
}) do
    local got = f(c[2], c[3])
    if got ~= c[4] then bad = bad + 1 end
    out[#out + 1] = (got == c[4] and "PASS " or "FAIL ") .. c[1] .. ": " .. tostring(got)
end
return (bad == 0 and "PASS all" or "FAIL " .. bad) .. string.char(10) .. table.concat(out, string.char(10))
