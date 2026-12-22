-- t_rose_start.lua (bot test, 2026-12-22): Shadows of Rose started together from the lobby. Pure parts of coop8_rose.lua: the start's
-- text, who follows it and how.
local bad, n = {}, 0
local function eq(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) .. " (want " .. tostring(want) .. ")" end end
if not (coop8_rose_field and coop8_rose_params and coop8_rose_way and coop8_rose_playing) then return "FAIL coop8_rose.lua missing" end
eq("a new game's field", coop8_rose_field(true, 1948795948), "n1948795948")
eq("a new game, difficulty not read", coop8_rose_field(true, 0), "n0")
eq("a load's field", coop8_rose_field(false, 1948795948), "-")
local p = coop8_rose_params("n1948795948")
eq("read back: new", p.new, true) eq("read back: difficulty", p.diff, 1948795948)
p = coop8_rose_params("n0") eq("new without a difficulty", p.new and p.diff == nil, true)
p = coop8_rose_params("-") eq("a load", p.new, false)
eq("rubbish", coop8_rose_params("dxv").new, false)
eq("too big a number", coop8_rose_params("n99999999999").diff, nil)
-- who follows and how: at (the main menu / the expansion's), own (has the expansion), new, world (F9's Joining)
local way = coop8_rose_way
eq("without the expansion", way({ at = "main", owned = false, new = true }), "not owned")
eq("from the main menu: her menu first", way({ at = "main", owned = true, new = true }), "open")
eq("at her menu, a new game", way({ at = "rose", owned = true, new = true }), "new")
eq("at her menu, a load: the host's world", way({ at = "rose", owned = true }), "world")
eq("at her menu, a load, our own save wanted", way({ at = "rose", owned = true, own = true }), "own")
eq("loading, or in play", way({ at = nil, owned = true, new = true }), "wait")
-- the session's words for where its host is
eq("a host in her story", coop8_rose_playing("Shadows of Rose 2-3"), true)
eq("a host in the main story", coop8_rose_playing("Chapter 2-1"), false)
eq("a host at the menu", coop8_rose_playing("-"), false)
eq("nothing known", coop8_rose_playing(nil), false)
local k, f, s, any = coop8_lobby_parse_start("lobbystart rose n1948795948 123001 1")
eq("the start's kind", k, "rose") eq("its field", f, "n1948795948") eq("its stamp", s, "123001") eq("anyway", any, true)
return (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (#bad > 0 and " | " .. table.concat(bad, " | ") or "")
