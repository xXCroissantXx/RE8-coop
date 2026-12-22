-- t_hostworld_way.lua (bot test, 2026-12-22): how a guest in play takes the host's world. The game can't change stories in play
-- (bots: a main-story guest given Rose's world stood at her spot as Ethan in an empty prologue, the other way round in an empty
-- room of hers): then by way of the main menu. The rule, the place it is asked, and the start from the main menu it leads to.
local f, to = coop8_hostworld_way, coop8_lobby_host_way
if type(f) ~= "function" or type(to) ~= "function" then return "FAIL coop8_hostworld_way / coop8_lobby_host_way missing" end
local bad, n = {}, 0
local function eq(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) end end
eq("main to main, a save", f({ rose = false, world_rose = false, none = false }), "read")
eq("main to main, no save", f({ rose = false, world_rose = false, none = true }), "bare")
eq("Rose's to Rose's", f({ rose = true, world_rose = true, none = false }), "bare")
eq("Rose's to Rose's, a co-op save with this host", f({ rose = true, world_rose = true, none = false, coop = true }), "read")
eq("main to main, a co-op save and no other", f({ rose = false, world_rose = false, none = false, coop = true }), "read")
-- the world that comes is of the story we asked for (review 2026-12-22: the host backed out of one and started the other)
local s = coop8_hostworld_story_ok
eq("asked for Rose's", s("rose", false, false, true), true)
eq("asked for Rose's, the main one comes", s("rose", false, false, false), false)
eq("asked for the main one, Rose's comes", s("main", false, false, true), false)
eq("asked for the main one", s("main", false, true, false), true)
eq("in play, a newer copy", s(nil, true, true, true), true)
eq("in play, of the other story", s(nil, true, false, true), false)
eq("main to Rose's", f({ rose = false, world_rose = true, none = false }), "menu")
eq("Rose's to main", f({ rose = true, world_rose = false, none = true }), "menu")
eq("not in a session", to({ state = "idle", chapter = "Shadows of Rose 3" }, true), nil)
eq("the host at the menu", to({ state = "joined", chapter = "-" }, true), nil)
eq("the host in Rose's story", to({ state = "joined", chapter = "Shadows of Rose 3" }, true), "rose")
eq("without the expansion", to({ state = "joined", chapter = "Shadows of Rose 3" }, false), "not owned")
eq("the host in the main story", to({ state = "joined", chapter = "Chapter 2-1" }, false), "continue")
return (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (#bad > 0 and " | " .. table.concat(bad, " | ") or "")
