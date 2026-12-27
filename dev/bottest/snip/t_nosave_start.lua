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
-- A guest's co-op saves go into the player's slots, never the autosave: the game's menu then has Load Game but no Continue (split screen's
-- player 2 on the second evening, 2026-12-26: "you have no save to continue")
local saved = coop8_lobby_saved
if not saved then return "FAIL coop8_lobby_saved missing" end
check("Continue there", saved(true, true, { [0] = 5 }), true)
check("Continue there, the table not read", saved(true, true, nil), true)
check("no autosave, a save in a slot", saved(false, true, { [6] = 5 }), true)
check("Load Game for the other story's saves only", saved(false, true, {}), false)
check("Load Game, the table not read", saved(false, true, nil), false)
check("New Game only", saved(false, false, {}), false)
return (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (#bad > 0 and " | " .. table.concat(bad, " | ") or "")
