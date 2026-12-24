-- t_hit_sum.lua (dev test): two players hitting one enemy at the same moment both count (each game told the other only the health it had
-- come to, the same number, and one hit was lost; bots 2026-12-23, Heisenberg's mech fight).
local bad = {}
local function want(what, got, w) if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " not " .. tostring(w) end end
local L = coop8_enemies_land
if not L then return "FAIL coop8_enemies_land missing" end
--   L(health here, the value one of theirs is still landing on, the friend's health, what the friend's player did) -> where it goes here, or nil
want("only theirs", L(52000, nil, 48000, 4000), 48000)
want("both at once", L(48000, nil, 48000, 4000), 44000)
want("ours came first and they know", L(44000, nil, 44000, 0), nil)
want("theirs again while the first lands", L(100, 80, 60, 20), 60)
want("ours in between, theirs again", L(70, 80, 60, 20), 50)
want("an older friend: no number", L(52000, nil, 48000, nil), 48000)
want("an older friend, at once", L(48000, nil, 48000, nil), nil)
want("theirs is behind, no damage", L(40000, nil, 48000, nil), nil)
want("ours lower, theirs counts too", L(40000, nil, 48000, 4000), 36000)
want("kills it: just dead, not below", L(3000, nil, 1000, 4000), 0)
-- one its own game holds alive (a boss at 1, for his scene) isn't killed by setting its health (review 2026-12-23)
local H = coop8_enemies_set_to
if not H then return "FAIL coop8_enemies_set_to missing" end
want("held at 1", H(0, true), 1)
want("held, above", H(80, true), 80)
want("not held", H(0, false), 0)
-- a boss with a stop in his health (Heisenberg: 9000, where the fight goes on on foot; then 1, for his finale): our game's own hits stop
-- there, the friend's went past it and killed him in the middle of the fight
local C, K = coop8_enemies_stop_at, coop8_enemies_kill_ok
if not C or not K then return "FAIL coop8_enemies_stop_at / _kill_ok missing" end
want("no stop: as it is", C(5000, 0, 1000, nil), 0)
want("far above", C(50000, 46000, 46000, 9000), 46000)
want("past the stop, theirs isn't there yet", C(11999, 5001, 9999, 9000), 9001)
want("theirs has reached it", C(11999, 7000, 9000, 9000), 9000)
want("from just above, theirs there", C(9001, 5001, 9000, 9000), 9000)
want("from just above, theirs not", C(9001, 5001, 9001, 9000), nil)
want("on foot", C(9000, 5000, 5000, 9000), 5000)
want("on foot here, their hit from before it", C(9000, 5000, 11997, 9000), nil)
-- what is told of our own hits: each once, also while a friend's hit is still landing (known = where that one brings it)
local T = coop8_enemies_tell
if not T then return "FAIL coop8_enemies_tell missing" end
local e = { hp = 20000, target = 16000 }
want("ours and theirs landed", T(e, 12000), 4000)
want("the same look again", T(e, 12000), nil)
want("another of ours", T(e, 11000), 1000)
e = { hp = 20000, target = 16000 }
want("ours first, theirs not landed", T(e, 12000), 4000)
want("then theirs lands", T(e, 8000), 4000)
e = { hp = 11997 }
want("none of theirs", T(e, 9000), 2997)
want("nothing new", T(e, 9000), nil)
want("where it stands", e.hp, 9000)
want("his last bit stays", C(2000, 0, 0, 9000), 1)
want("nothing left to take", C(1, 0, 0, 9000), nil)
want("a kill of anybody else", K(5000, nil), true)
want("his in the mech part", K(9001, 9000), false)
want("his on foot: his finale killed him there", K(9000, 9000), true)
want("his at the end", K(1, 9000), true)
return #bad == 0 and "PASS all" or ("FAIL " .. table.concat(bad, "; "))
