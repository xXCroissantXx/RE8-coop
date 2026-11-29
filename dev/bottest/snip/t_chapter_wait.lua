-- t_chapter_wait.lua (dev test, pure): when the friend's game enters the next chapter, a game that moved its own
-- story in the last 30 s (playing at the end of the same chapter) waits up to 60 s for its own chapter change,
-- which loads the map; the scripted change loads the story but not the map (playtest 2026-11-29 11:57:14/17).
local f = coop8_story_follow_decision
if not f then return "FAIL coop8_story_follow_decision missing" end
local out, bad = {}, 0
local function check(what, own_age, pend_age, want)
    local got = f(own_age, pend_age)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = string.format("%s %s: %s (want %s)", got == want and "PASS" or "FAIL", what, tostring(got), want)
end
check("own step 3 s ago, friend changed 1 s ago", 3, 1, "wait")
check("own step 3 s ago, friend changed 61 s ago", 3, 61, "follow")
check("no own step for 5 min (behind)", 300, 1, "follow")
check("never stepped here", nil, 1, "follow")
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
