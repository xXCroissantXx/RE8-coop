-- t_no_chapter_jump.lua (dev test, bot in a chapter before the friend's): the friend's later chapter never makes this
-- game jump there with the scripted chapter change (it loads the story but not the map: bot B 2026-11-29, a grey
-- world next to the friend; the owner's vineyard in the playtest). The player is told instead, and the story
-- sharing keeps running (no pending jump left blocking it).
local before = coop8_current_chapter and coop8_current_chapter()
local orig = coop8_join_say
local ME = { t0 = os.clock(), said = {} }
TNJ = ME
coop8_join_say = function(t) ME.said[#ME.said + 1] = t if orig then return orig(t) end end
-- the player is told once per chapter in a game: each run in the same game takes the next later chapter (2026-11-30:
-- a second run in one game was never told again, by design)
-- The told chapters are kept by coop8_story.lua (gone when it is loaded again): past the list's end every chapter in it
-- was told in this game, and the test proves nothing (SKIP; 2026-12-02, a 7th run read as a failure)
TNJ_GEN = TNJ_GEN or coop8_story_gen
if TNJ_GEN ~= coop8_story_gen then TNJ_RUNS, TNJ_GEN = 0, coop8_story_gen end
TNJ_RUNS = (TNJ_RUNS or 0) + 1
local LATER = { "Chapter2_2", "Chapter2_3", "Chapter2_4", "Chapter2_5", "Chapter2_6", "Chapter2_7" }
if not NJ_TO and TNJ_RUNS > #LATER then
    TNJ = { result = "SKIP t_no_chapter_jump: every later chapter in its list was told already in this game (once each, by design); load coop8_story again to run it" }
    return TNJ.result
end
local to = NJ_TO or LATER[(TNJ_RUNS - 1) % #LATER + 1]
local ok = coop8_story_follow_chapter and pcall(coop8_story_follow_chapter, to)
re.on_frame(function()
    if TNJ ~= ME or ME.result then return end
    if os.clock() - ME.t0 > 20 then
        coop8_join_say = orig
        local now_ch = coop8_current_chapter and coop8_current_chapter()
        local pend = coop8_story_pending_count and coop8_story_pending_count() or -1
        local told = #ME.said > 0
        ME.result = ((now_ch == before and told and pend == 0) and "PASS" or "FAIL") ..
            string.format(" chapter %s -> %s, told: %s, story items still pending: %d (want the same chapter, told, 0)",
                tostring(before), tostring(now_ch), ME.said[1] or "no", pend)
    end
end)
return "running 20 s from " .. tostring(before)
