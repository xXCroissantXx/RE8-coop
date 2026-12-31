-- t_mercs_rules.lua (bot test, 2026-12-22): The Mercenaries played together. Pure parts of coop8_mercs.lua (and what the lobby and
-- the join make of the mode): docs/superpowers/specs/2026-12-22-mercenaries-design.md
local bad, n = {}, 0
local function eq(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) .. " (want " .. tostring(want) .. ")" end end
if not (coop8_mercs_field and coop8_mercs_params and coop8_mercs_way and coop8_mercs_leave and coop8_mercs_all_at_exit
    and coop8_mercs_clock_fix and coop8_mercs_line and coop8_mercs_playing) then return "FAIL coop8_mercs.lua missing" end
-- the start's text
eq("a stage's field", coop8_mercs_field(3), "s3")
eq("no stage", coop8_mercs_field(nil), "-")
eq("read back", coop8_mercs_params("s3").stage, 3) eq("the last stage", coop8_mercs_params("s11").stage, 11)
eq("no such stage", coop8_mercs_params("s12").stage, nil) eq("rubbish", coop8_mercs_params("d5vt").stage, nil)
eq("it is this mode's", coop8_mercs_params("-").merc, true)
local k, f, s, any = coop8_lobby_parse_start("lobbystart merc s3 123001 1")
eq("the start's kind", k, "merc") eq("its field", f, "s3") eq("its stamp", s, "123001") eq("anyway", any, true)
-- a guest's way in: at "main" (the main menu), "mode" (the mode's own menu), nil (loading, in play)
local way = coop8_mercs_way
eq("without the expansion", way({ at = "main", owned = false, stage = 0, chars = 2 }), "not owned")
eq("from the main menu", way({ at = "main", owned = true, stage = 0, chars = 2 }), "open")
eq("at its menu, two characters", way({ at = "mode", owned = true, stage = 0, chars = 2 }), "pick")
eq("at its menu, one character", way({ at = "mode", owned = true, stage = 0, chars = 1 }), "start")
eq("at its menu, the host in a stage already", way({ at = "mode", owned = true, chars = 2 }), "next")
eq("loading", way({ owned = true, stage = 0, chars = 2 }), "wait")
-- leaving a place (requestTransitionArea). flow 17: the shop, 1: fighting
local leave = coop8_mercs_leave
eq("alone, the shop", leave({ flow = 17 }), "game")
eq("together, the shop: wait at the exit", leave({ flow = 17, party = true }), "hold")
eq("together, the shop, the mod's own", leave({ flow = 17, party = true, mine = true }), "game")
eq("together, an area done: tell", leave({ flow = 1, party = true }), "goal")
eq("alone, an area done", leave({ flow = 1 }), "game")
eq("an area done, the mod's own", leave({ flow = 1, party = true, mine = true }), "game")
eq("already leaving", leave({ flow = 9, party = true }), "game")
-- everyone at the shop's exit? me: { floor, exit }, friends: { floor, exit, state = "in" | "coming" | nil, gone }
local all = coop8_mercs_all_at_exit
eq("nobody else", all({ floor = 2, exit = true }, {}), true)
eq("we aren't there", all({ floor = 2 }, { { state = "in", floor = 2, exit = 2 } }), false)
eq("both there", all({ floor = 2, exit = true }, { { state = "in", floor = 2, exit = 2 } }), true)
eq("the friend shops", all({ floor = 2, exit = true }, { { state = "in", floor = 2 } }), false)
eq("the friend is still at the results", all({ floor = 2, exit = true }, { { state = "in", floor = 1 } }), false)
eq("their exit of the last shop", all({ floor = 2, exit = true }, { { state = "in", floor = 2, exit = 0 } }), false)
eq("the friend picks a character", all({ floor = 0, exit = true }, { { state = "coming" } }), false)
eq("the friend is gone", all({ floor = 2, exit = true }, { { state = "in", floor = 2, gone = true } }), true)
eq("the friend quit", all({ floor = 2, exit = true }, { { floor = 2 } }), true)
eq("one of two", all({ floor = 2, exit = true }, { { state = "in", floor = 2, exit = 2 }, { state = "in", floor = 2 } }), false)
-- the clock: the host's; small differences are left
local fix = coop8_mercs_clock_fix
eq("the same", fix(100, 100.05), nil) eq("behind", fix(98, 100), 2) eq("ahead", fix(101.5, 100), -1.5)
eq("not known", fix(nil, 100), nil) eq("theirs over", fix(3, 0), nil)
-- the lines: merc <word> <run> <floor> [<value>]
local l = coop8_mercs_line("merc clock 123001 1 170.25")
eq("the word", l and l.word, "clock") eq("the run", l and l.run, "123001") eq("the floor", l and l.floor, 1) eq("the value", l and l.value, 170.25)
l = coop8_mercs_line("merc exit 123001 2") eq("no value", l and l.value, nil) eq("floor 2", l and l.floor, 2)
eq("not ours", coop8_mercs_line("merci"), nil) eq("no run", coop8_mercs_line("merc exit"), nil)
-- the lobby and the join
eq("the session's words", coop8_chapter_label("Mercenaries"), "The Mercenaries")
eq("a host in the mode", coop8_mercs_playing("The Mercenaries"), true) eq("a host in the story", coop8_mercs_playing("Chapter 2-1"), false)
eq("a host at the menu", coop8_mercs_playing("-"), false)
eq("another story than chapter 2-1", coop8_other_story("Mercenaries", "Chapter2_1"), true) eq("and than hers", coop8_other_story("Chapter10_0", "Mercenaries"), true)
eq("the same mode", coop8_other_story("Mercenaries", "Mercenaries"), false) eq("not known", coop8_other_story(nil, "Mercenaries"), false)
eq("the end of a stage still counting", coop8_mercs_end_busy(24), true) eq("the stage's result", coop8_mercs_end_busy(12), false) eq("fighting", coop8_mercs_end_busy(1), false)
eq("no limit on the ground in the mode", coop8_revive_give_up(500, 0, true), nil) eq("90 s in the story", coop8_revive_give_up(91, 0, false) ~= nil, true) eq("a friend gone ends it there too", coop8_revive_give_up(5, 41, true) ~= nil, true)
local sx, sy, sz = coop8_mercs_spot_pos(coop8_mercs_spot(2.7, -33.7, 84.4)) eq("an orb's place there and back", sx ~= nil and math.abs(sx - 2.7) <= 0.3 and math.abs(sy + 33.7) <= 0.3 and math.abs(sz - 84.4) <= 0.3, true)
eq("in a line", (function() local q = coop8_mercs_line("merc orb 123001 1 " .. string.format("%d", coop8_mercs_spot(-300.2, 5.1, -1999.6))) local a, b, c = coop8_mercs_spot_pos(q.value) return math.abs(a + 300.2) <= 0.3 and math.abs(b - 5.1) <= 0.3 and math.abs(c + 1999.6) <= 0.3 end)(), true)
eq("off the map", coop8_mercs_spot(5000, 0, 0), nil) eq("no place", coop8_mercs_spot_pos(nil), nil)
eq("a joiner may say its lines", (function() local r = coop8_join_state.role coop8_join_state.role = "joiner" local a = coop8_join_allows("merc exit 1 2") coop8_join_state.role = r return a end)(), true)
-- a menu stops that game's clock: with a friend in the run it goes on (checked every quarter second)
do
    local F = coop8_mercs_clock_still
    local st, take = nil, nil
    if F then
        st, take = F(nil, 100, 10) eq("clock still: the first look takes nothing", take == 0 and st.left == 100, true)
        st, take = F(st, 99.9, 10.1) eq("clock still: a running clock is left alone", take == 0 and st.left == 99.9 and st.t == 10.1, true)
        st, take = F(st, 99.9, 10.2) eq("clock still: not at once", take == 0 and st.t == 10.1, true)
        st, take = F(st, 99.9, 10.4) eq("clock still: a stopped one gets the time that went by", math.abs(take - 0.3) < 1e-6 and math.abs(st.left - 99.6) < 1e-6 and st.t == 10.4, true)
        st, take = F({ left = 50, t = 10 }, 50, 13) eq("clock still: our own standstill (a load) is none", take == 0 and st.t == 13, true)
        st, take = F({ left = 50, t = 10 }, 50, 9) eq("clock still: the script's clock started again", take == 0 and st.t == 9, true)
    else eq("clock still: there", false, true) end
end
-- a friend is seen as the character they play here, unless they picked a look of their own
do
    local F = coop8_look_out or function() end
    eq("look: Chris in the mode", F("ethan", "pl2001", true), "chris_gear") eq("look: Ethan in the mode", F("ethan", "pl1000", true), "ethan")
    eq("look: Heisenberg in the mode", F("ethan", "pl4000", true), "heisenberg") eq("look: Lady Dimitrescu in the mode", F("ethan", "pl6000", true), "dimitrescu")
    eq("look: the story's pick doesn't count there", F("rose", "pl2001", true), "chris_gear") eq("look: nor for Ethan", F("rose", "pl1000", true), "ethan")
    eq("look: the story's pick in the story", F("rose", "pl2001", false), "rose")
    eq("way: picked in the lobby", way({ at = "mode", owned = true, stage = 0, chars = 2, picked = true }), "start")
    eq("way: several, none picked", way({ at = "mode", owned = true, stage = 0, chars = 2 }), "pick")
    eq("unlocks: text and back", coop8_mercs_bits(coop8_mercs_unbits("100000000001", 0, 12), 0, 11), "100000000001")
    eq("unlocks: a damaged file", coop8_mercs_unbits("10x0", 1, 4), nil) eq("unlocks: another length", coop8_mercs_unbits("100", 1, 4), nil) eq("look: the story is as it was", F("ethan", "pl2001", false), "ethan")
    eq("look: no pick, no player", F(nil, nil, true), "ethan")
end
eq("the goal's clock", coop8_mercs_goal_left and string.format("%.3f", coop8_mercs_goal_left(142.3391)), "142.335")
eq("and in its line", (coop8_mercs_line("merc goal 123001 1 142.335") or {}).value, 142.335)
-- review 2026-12-22
eq("a player whose stage is over isn't waited for", coop8_mercs_all_at_exit({ floor = 2, exit = true }, { { state = "ended", floor = 1 } }), true)
eq("one still loading is", coop8_mercs_all_at_exit({ floor = 2, exit = true }, { { state = "coming" } }), false)
do
    local M, here, F = coop8_mercs, coop8_mercs_here, coop8_mercs_drops or function() end
    local run, peers = M.run, M.peers
    coop8_mercs_here = function() return true end
    M.run, M.peers = { id = "5" }, { { state = "in", t = os.clock() }, { state = "coming", t = os.clock() } }
    eq("the world of our own run", F(1, "crate X"), false) eq("not of one still on the way", F(2, "crate X"), true) eq("nor of a stranger", F(3, "ekill X"), true)
    eq("nor a stranger's bomb", F(3, "wbomb 1 mine 1 2 3 1 0 0 0"), true) eq("nor what it blows up", F(3, "wblast mine 1 2 3"), true) eq("one of our own run is seen", F(1, "wblast mine 1 2 3"), false)
    eq("their body all the same", F(3, "look chris"), false) eq("and the mode's lines", F(3, "merc in 5 1"), false)
    eq("only a player in our run can come", coop8_mercs_fights and coop8_mercs_fights(1) and not coop8_mercs_fights(2), true)
    M.run = { id = "own" } eq("alone: no friend's world", F(1, "door X"), true)
    coop8_mercs_here = function() return false end eq("the story as it was", F(1, "crate X"), false)
    coop8_mercs_here, M.run, M.peers = here, run, peers
end
return (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (#bad > 0 and " | " .. table.concat(bad, " | ") or "")
