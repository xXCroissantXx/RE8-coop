-- t_doll_rules.lua (dev test, pure): a doll taken out of one of Rose's diorama puzzles leaves the friend's too (bots 2026-12-30: put in, it came
-- in both; taken out, it stood on in the friend's game with its item in both bags)
local out, take = coop8_rose_doll_out, coop8_rose_doll_take
if not (out and take) then return "FAIL coop8_rose_doll_out / coop8_rose_doll_take missing" end
local bad, n = {}, 0
local function ok(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) end end
local P0, P1 = "DollSetPoint00InteractCheck", "DollSetPoint01InteractCheck"
-- out(where it was, where it is now) -> the place it left, told the friend
ok("taken", out(P0, "DisAppear"), P0)
ok("being taken", out(P0, "DollSetPoint00Release"), P0)
ok("taken back once the puzzle is solved", out("ClearInteractCheck", "CorrectDoll"), "ClearInteractCheck")
ok("still there", out(P0, P0), nil)
ok("not known before (just loaded)", out(nil, "DisAppear"), nil)
ok("never there", out("DisAppear", "DisAppear"), nil)
ok("put in", out("DisAppear", P0), nil)
ok("on its way out: told already", out("DollSetPoint00Release", "DisAppear"), nil)
ok("the puzzle is solved: still there", out(P0, "ClearInteractCheck"), nil)
ok("the puzzle burns", out(P0, "ClearNoInteract"), nil)
-- take(ours now, the place the friend's left, s since we could first look) -> "out", "wait" or nil (over)
ok("ours stands there: out", take(P0, P0, 0), "out")
ok("ours is on its way there yet (the friend put it in a moment ago)", take("DisAppear", P0, 1), "wait")
ok("... not for ever: the next time it is put in stays", take("DisAppear", P0, 6), nil)
ok("ours stands elsewhere by now", take(P1, P0, 0), "wait")
ok("... over", take(P1, P0, 6), nil)
ok("our area isn't loaded: the word waits", take(nil, P0, 900), "wait")
ok("our player is taking it too", take("DollSetPoint00Release", P0, 1), "wait")
-- free(the place it left, the doll, the place's own state here) -> true: the place is freed for the next doll
local free = coop8_rose_doll_free or function() return "missing" end
ok("its place is still taken by it: freed", free(P0, "Doll01", "Doll01InteractOn"), true)
ok("free already", free(P0, "Doll01", "InterachCheck"), false)
ok("another doll stands there by now", free(P0, "Doll01", "Doll02InteractOn"), false)
ok("another is on its way in", free(P0, "Doll01", "Doll02Placed"), false)
ok("the puzzle is solved: no places any more", free("ClearInteractCheck", "Doll01", "End"), false)
return #bad == 0 and "PASS " .. n .. " checks" or "FAIL " .. table.concat(bad, "; ")
