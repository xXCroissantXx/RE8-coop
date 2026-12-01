-- t_scene_share.lua (dev test, instant): a scene this game starts goes to the friend only when it is a cutscene (one
-- that can be skipped); a scene you play in or look at (a book, Rose's crib, carrying her) stays this game's own
-- (coop8_story.lua coop8_story_share_decision; owner 2026-11-30: "for things like the books that interactable I
-- don't think the player should be pulled to those").
local f = coop8_story_share_decision
if not f then return "FAIL: coop8_story_share_decision missing" end
local CASES = {
    { 0.1, false, false, "wait", "just asked for, not running yet" },
    { 0.1, true, true, "wait", "running at once: still waits SHARE_AFTER" },
    { 0.5, true, true, "send", "a cutscene (can be skipped)" },
    { 0.5, true, false, "keep", "a scene you play in (can't be skipped)" },
    { 2.0, false, false, "wait", "asked for, not running yet (a load)" },
    { 6.0, false, false, "drop", "never ran here" },
    { 6.0, true, true, "send", "ran late: still a cutscene" },
}
local bad = {}
for _, c in ipairs(CASES) do
    local got = f(c[1], c[2], c[3])
    if got ~= c[4] then bad[#bad + 1] = string.format("%s: %s, want %s", c[5], tostring(got), c[4]) end
end
return (#bad == 0 and "PASS " or "FAIL ") .. string.format("%d cases; wrong: %s", #CASES, #bad == 0 and "none" or table.concat(bad, "; "))
