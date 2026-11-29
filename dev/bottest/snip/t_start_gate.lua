-- t_start_gate.lua (bot test, final review M5): the session host's start counts only from the menu (the menu's own
-- Ethan), not a load in play (a death or checkpoint reload). Prints "TSG <menu|play> <true|false>".
local p = sdk.get_managed_singleton("app.PropsManager")
local pl = p and p:get_field("<Player>k__BackingField")
local where = (pl and coop8_menu_player and coop8_menu_player(pl)) and "menu" or "play"
if type(coop8_lobby_start_gate) ~= "function" then return "TSG FAIL: coop8_lobby_start_gate missing" end
local g = coop8_lobby_start_gate()
local ok = (where == "menu") == (g == true)
return "TSG " .. where .. " gate=" .. tostring(g) .. (ok and " PASS" or " FAIL")
