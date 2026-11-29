-- t_chapter_back.lua (dev test, pure): a game never follows the friend into an earlier chapter (bot A, 2026-11-29: a
-- game in Chapter2_2 followed its friend back to Chapter2_1 just after loading and crashed, c0000005). The only
-- "backward" moves allowed are the hub Chapter2_6 into its side chapters 2_3 / 2_4 / 2_5.
local f = coop8_story_chapter_follow_allowed
if not f then return "FAIL coop8_story_chapter_follow_allowed missing" end
local out, bad = {}, 0
local function check(cur, to, want)
    local got = f(cur, to)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = string.format("%s %s -> %s: %s (want %s)", got == want and "PASS" or "FAIL", cur, to, tostring(got), tostring(want))
end
check("Chapter2_2", "Chapter2_1", false)
check("Chapter2_1", "Chapter2_2", true)
check("Chapter2_6", "Chapter2_3", true)
check("Chapter2_6", "Chapter2_5", true)
check("Chapter2_6", "Chapter2_1", false)
check("Chapter2_6", "Chapter2_2", false)
check("Chapter2_1", "Chapter1", false)
check("Chapter1", "Chapter2_1", true)
check("Chapter3_1", "Chapter2_6", false)
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
