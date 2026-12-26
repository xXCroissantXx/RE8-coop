-- t_results_rules.lua (dev test): the co-op part of The Mercenaries' result (coop8_results.lua): who killed what, for how many points
local bad, n = {}, 0
local function want(what, got, w) n = n + 1 if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " not " .. tostring(w) end end
local K, G, L, P, R = coop8_results_kill, coop8_results_gain, coop8_results_line, coop8_results_places, coop8_results_rows
if not (K and G and L and P and R) then return "FAIL coop8_results.lua missing" end
-- a kill of ours and what the game gave for it come in either order; a friend's gives us nothing here
local t = { kills = 0, points = 0, open = {} }
K(t, "a", true, 10.0) want("our kill counts at once", t.kills, 1) want("its points aren't known yet", t.points, 0)
G(t, { "a" }, 300, 10.1) want("its points", t.points, 300)
G(t, { "b" }, 450, 11.0) want("points of a kill nobody claimed yet", t.points, 300)
K(t, "b", true, 11.2) want("ours after all", t.points, 750) want("two kills", t.kills, 2)
G(t, { "c" }, 500, 12.0) K(t, "c", false, 12.1) want("the friend's kill", t.points, 750) want("not ours", t.kills, 2)
K(t, "d", false, 13.0) G(t, { "d" }, 500, 13.1) want("the friend's, told first", t.points, 750)
-- two at once, one of them the friend's: half each
G(t, { "e", "f" }, 1000, 14.0) K(t, "e", true, 14.0) K(t, "f", false, 14.0) want("two at once", t.points, 1250)
-- the same place brings out another one later: counted again, and an old gain never goes to it
G(t, { "g" }, 700, 15.0) K(t, "g", true, 40.0) want("long after: not that one's points", t.points, 1250) want("but a kill", t.kills, 4)
K(t, "a", true, 50.0) G(t, { "a" }, 300, 50.0) want("the same place again", t.points, 1550)
-- both games saw it die by themselves (a hazard, two hits at once): one of us has it, whoever's word stands (review 2026-12-26)
local H = coop8_results_heard
if not H then return "FAIL coop8_results_heard missing" end
local h = { kills = 0, points = 0, open = {} }
K(h, "a", true, 10.0) G(h, { "a" }, 300, 10.0) H(h, "a", 10.3, false) want("theirs stands: not ours", h.kills .. " " .. h.points, "0 0")
K(h, "b", true, 20.0) G(h, { "b" }, 300, 20.0) H(h, "b", 20.3, true) want("ours stands", h.kills .. " " .. h.points, "1 300")
H(h, "c", 30.0, false) K(h, "c", true, 30.1) G(h, { "c" }, 300, 30.1) want("theirs heard first", h.kills .. " " .. h.points, "1 300")
K(h, "d", true, 40.0) H(h, "d", 40.1, false) G(h, { "d" }, 300, 40.2) want("its points come last", h.kills .. " " .. h.points, "1 300")
K(h, "e", true, 50.0) G(h, { "e" }, 300, 50.0) H(h, "e", 50.1, false) H(h, "e", 50.2, false) want("told twice: taken off once", h.kills .. " " .. h.points, "1 300")
K(h, "f", true, 60.0) G(h, { "f" }, 300, 60.0) H(h, "f", 80.0, false) want("long after: another one there", h.kills .. " " .. h.points, "2 600")
H(h, "g", 81.0, true) K(h, "g", true, 81.1) G(h, { "g" }, 300, 81.1) want("heard, ours stands", h.kills .. " " .. h.points, "3 900")
-- a line: L(text) -> run, character, kills, points
local run, c, k, p = L("mtally 1798299092001 4 12 34500")
want("run", run, "1798299092001") want("character", c, 4) want("kills", k, 12) want("points", p, 34500)
want("another word", (L("mtallyx 1 1 1 1")), nil) want("cut short", (L("mtally 1 1 1")), nil) want("no such character", select(2, L("mtally 1 9 1 1")), nil)
want("too long a number", (L("mtally 1 1 1 99999999999999")), nil)
-- where they stand: ourselves first; one each side of the rank, two below each other with more
local function at(m) local o = {} for i, q in ipairs(P(m)) do o[i] = (q.x < 960 and "L" or "R") .. q.y end return table.concat(o, " ") end
want("two", at(2), "L610 R610") want("three", at(3), "L610 R540 R680") want("four", at(4), "L540 L680 R540 R680") want("alone: nothing", #P(1), 0)
-- the rows: ourselves, then the others who played this run, a friend who left too
local rows = R({ me = { char = "Chris", kills = 1, points = 300 }, others = { { name = "Bea", char = "Ethan", kills = 12, points = 34500, k = 2 }, { name = "Al", kills = 0, points = 0, k = 1 } } })
want("rows", #rows, 3) want("ourselves first", rows[1].name, "You") want("then by their place", rows[2].name, "Al")
want("one kill", rows[1].text, "1 kill") want("kills", rows[3].text, "12 kills") want("points", rows[3].points, "34500 points")
want("character", rows[1].char, "Chris") want("not known", rows[2].char, "")
return #bad == 0 and ("PASS " .. n .. "/" .. n) or ("FAIL " .. table.concat(bad, "\nFAIL "))
