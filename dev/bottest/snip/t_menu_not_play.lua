-- t_menu_not_play.lua (bot test, 2026-11-29): at the title screen / main menu the game's "player" is the menu's own
-- Ethan (pl9000 in the MainMenu folder). That is not play: coop8_in_play / coop8_settled say no, and the friend's body
-- script finds no player (no samples of the menu Ethan sent, no events handled there). Run with the copy at the main
-- menu. Prints "TMP PASS", "TMP FAIL: ..." or "SKIP: ...".
local pm = sdk.get_managed_singleton("app.PropsManager")
local go = pm and pm:get_field("<Player>k__BackingField")
local f = go and go:call("get_Folder")
local path = f and f:call("get_Path")
if path ~= "MainMenu" then return "SKIP: not at the main menu (player folder " .. tostring(path) .. ")" end
local bad = {}
if type(coop8_menu_player) ~= "function" then bad[#bad + 1] = "coop8_menu_player missing"
elseif coop8_menu_player(go) ~= true then bad[#bad + 1] = "the menu's Ethan isn't seen as the menu's" end
if coop8_in_play and coop8_in_play() then bad[#bad + 1] = "coop8_in_play() true at the main menu" end
if coop8_settled and coop8_settled(os.clock()) then bad[#bad + 1] = "coop8_settled() true at the main menu" end
return #bad == 0 and "TMP PASS" or ("TMP FAIL: " .. table.concat(bad, "; "))
