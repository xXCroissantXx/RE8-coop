-- t_nosave_start.lua (dev test): how a guest follows the host from the main menu (coop8_lobby.lua). Only a player who surely
-- has no saves goes into the host's world with none of their own under it.
if not coop8_lobby_guest_way then return "FAIL coop8_lobby_guest_way missing" end
local bad, n = {}, 0
local function check(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) end end
local way = coop8_lobby_guest_way
check("new, no save", way("new", false, true), "new")
check("new, no Continue, not sure", way("new", false, false), "new")
check("new, a save", way("new", true, false), "ask_new")
check("playing, a save", way("continue", true, false), "continue")
check("playing, surely none", way("continue", false, true), "bare")
check("playing, not sure", way("continue", false, false), "ask")
check("a save wins", way("continue", true, true), "continue")
return (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (#bad > 0 and " | " .. table.concat(bad, " | ") or "")
