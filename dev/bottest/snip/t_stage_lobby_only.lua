-- t_stage_lobby_only.lua (bot test, owner 2026-12-21: "the main menu to remain the same but the actual co-op lobby to
-- have the new look"): who stands in the field (coop8_stage_wanted) - a real session's members only while the lobby
-- page shows; the game's own main menu, a session or not, has nobody (so its own camera and look).
if not coop8_stage_wanted then return "FAIL coop8_stage_wanted missing" end
local bad, n = {}, 0
local function want(what, ok, info) n = n + 1 if not ok then bad[#bad + 1] = what .. (info ~= nil and (": " .. tostring(info)) or "") end end
local rows = { { id = "1", name = "H", host = true, look = "ethan" }, { id = "2", name = "G", look = "rose" } }
local hosting = { state = "hosting", members_list = rows }
want("hosting, the lobby shown", #coop8_stage_wanted(hosting, true) == 2, #coop8_stage_wanted(hosting, true))
want("hosting, the game's own menu", #coop8_stage_wanted(hosting, false) == 0, #coop8_stage_wanted(hosting, false))
want("joined, the lobby shown", #coop8_stage_wanted({ state = "joined", members_list = rows }, true) == 2)
want("no session", #coop8_stage_wanted({ state = "none", members_list = {} }, true) == 0)
want("the lobby, no members read yet: yourself", #coop8_stage_wanted({ state = "hosting", members_list = {} }, true) == 1)
want("the menu script answers", coop8_gamemenu_lobby_shown ~= nil)
return #bad == 0 and ("TSO PASS " .. n) or ("FAIL " .. table.concat(bad, "; "))
