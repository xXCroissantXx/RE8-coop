-- t_tank_rules.lua (dev only): the lycans' tank in Chris's chapter (coop8_gimmicks.lua): every player's air strike counts for all, and a friend moved there by its scene has it to shoot at
local n, bad = 0, {}
local function ok(what, v) n = n + 1 if not v then bad[#bad + 1] = what end end
local tell, show = coop8_gimmicks_count_tell, coop8_gimmicks_tank_show
ok("the rules are there", tell and show)
if tell and show then
    ok("the first look tells nothing", tell(1, nil, true) == false)
    ok("our strike: told", tell(1, 0, true) == true and tell(2, 1, true) == true)
    ok("nothing new", tell(1, 1, true) == false)
    ok("the friend's, put on ours: not told back", tell(2, 2, true) == false)
    ok("still loading: not told", tell(1, 0, false) == false)
    ok("a load put it back: not told", tell(0, 2, true) == false)
    ok("no count: not told", tell(nil, 0, true) == false)
    ok("hidden, our player beside it: shown", show("Chapter3_1", false, 35, true) == true)
    ok("hidden, our player still far (the game hides it there)", show("Chapter3_1", false, 83, true) == false)
    ok("shown already", show("Chapter3_1", true, 35, true) == false)
    ok("its scene plays or a load runs: not now", show("Chapter3_1", false, 35, false) == false)
    ok("another chapter's", show("Chapter2_6", false, 35, true) == false)
    ok("no place known", show("Chapter3_1", false, nil, true) == false)
end
-- the third strike breaks it (in the game that struck three times it dies of its own damage, at a count of 2); of players taking turns each has struck less
local done = coop8_gimmicks_tank_done
ok("the rule is there", done ~= nil)
if done then
    ok("two strikes: it stands", done(2, false, true) == false) ok("the third, whoever it was: it breaks", done(3, false, true) == true)
    ok("broken already", done(3, true, true) == false) ok("not in a load or a scene", done(3, false, false) == false) ok("no count", done(nil, false, true) == false)
end
return #bad == 0 and "PASS " .. n .. " checks" or "FAIL " .. table.concat(bad, "; ")
