-- t_join_action.lua (dev test, instant): a session joined from a session list while its host plays starts our game
-- at once (coop8_lobby.lua coop8_lobby_join_action; owner 2026-11-30: "when someone joins a session in the co op menu
-- the session is currently progressing they should join in automatically not have to press continue").
local f = coop8_lobby_join_action
if not f then return "FAIL: coop8_lobby_join_action missing" end
local CASES = {
    { { chapter = "Chapter 2-1", t = 100 }, 102, false, "start", "the host plays: start" },
    { { chapter = "Chapter 1", t = 100 }, 159, false, "start", "joined 59 s after the pick" },
    { { chapter = "-", t = 100 }, 102, false, "no", "the host is at the menu" },
    { { chapter = "", t = 100 }, 102, false, "no", "no chapter in the list" },
    { { chapter = "Chapter 2-1", t = 100 }, 102, true, "no", "already playing (joined from F9 / the pause menu)" },
    { { chapter = "Chapter 2-1", t = 100 }, 170, false, "no", "joined 70 s after the pick" },
    { { chapter = "Chapter 2-1", t = 100 }, 50, false, "no", "the clock went back" },
    { nil, 102, false, "no", "not joined from a list (a Steam invite from outside the game)" },
}
local bad = {}
for _, c in ipairs(CASES) do
    local got = f(c[1], c[2], c[3])
    if got ~= c[4] then bad[#bad + 1] = string.format("%s: %s, want %s", c[5], tostring(got), c[4]) end
end
return (#bad == 0 and "PASS " or "FAIL ") .. string.format("%d cases; wrong: %s", #CASES, #bad == 0 and "none" or table.concat(bad, "; "))
