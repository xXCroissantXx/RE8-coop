-- t_core_rules.lua (dev test): the Executioner's cores (coop8_cores.lua): each player's shots count once, in every game
local bad = {}
local function want(what, got, w) if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " not " .. tostring(w) end end
local LOOK, TAKE = coop8_cores_look, coop8_cores_take
if not LOOK or not TAKE then return "FAIL coop8_cores_look / coop8_cores_take missing" end
local s = {}
want("first look", LOOK(s, 1000, 0), nil)
want("nothing happened", LOOK(s, 1000, 1), nil)
want("our shot", LOOK(s, 800, 2), 200)
want("told once", LOOK(s, 800, 2.1), nil)
-- the friend's shot: put on here, never told back
want("theirs to put on", TAKE(s, 800, 300, 500), 300)
want("still owed", s.owe, 300)
want("landed: not ours", LOOK(s, 500, 2.2), nil)
want("nothing owed", s.owe, 0)
-- both at once: ours in the same look as theirs
want("theirs again", TAKE(s, 500, 100, 400), 100)
want("both landed: only ours told", LOOK(s, 350, 2.3), 50)
-- a second word before the first has landed
TAKE(s, 350, 50, 300)
want("two words: the sum", TAKE(s, 350, 60, 240), 110)
want("both land", LOOK(s, 240, 2.4), nil)
-- the re-sync's word: no shot, only how low it is there
want("lower there", TAKE(s, 240, 0, 200), 40)
LOOK(s, 200, 2.5)
want("higher there: nothing", TAKE(s, 200, 0, 900), nil)
-- broken there: broken here
want("broken there", TAKE(s, 200, 150, -1), 200)
want("and it falls", LOOK(s, 0, 2.6), nil)
want("already broken here", TAKE(s, 0, 100, -1), nil)
-- whole again (he comes back in a later fight)
want("whole again", LOOK(s, 2200, 3), nil)
want("owes nothing then", s.owe, 0)
want("a shot on it", LOOK(s, 2100, 3.1), 100)
-- the finishing shot: the game lets a core break only when his move there allows it (else it stays at 1); a copy makes no moves of its own
local TELL, KEEP = coop8_cores_tell or function() return "missing" end, coop8_cores_keep or function() return "missing" end
want("a plain shot", TELL(200, false, true), 200)
want("nothing", TELL(nil, false, true), nil)
want("the last shot on a copy: one more than it took", TELL(299, true, true), 300)
want("again on one at 1", TELL(nil, true, true), 1)
want("the last shot where he runs: his own matter", TELL(nil, true, false), nil)
local k = { hp = 1 }
want("told to the game that runs him", TAKE(k, 1, 1, 1), 1)
want("he may not break now: tried again", KEEP(k, 1, 0.6, false), true)
want("not for long", KEEP(k, 1, 1.6, false), false)
want("a plain shot not taken yet (a menu): kept", KEEP(k, 700, 60, false), true)
want("broken there: for good", KEEP(k, 1, 60, true), true)
-- a broken core sends the fight's story on, once for both games (2026-12-24: 100 -> 200 from the friend, then this game's own core: 300)
local ST = coop8_cores_step or function() return "missing" end
want("the first core, story at 100: goes on", ST("100", 1), true)
want("the friend's step came first: not again", ST("200", 1), false)
want("the second at 200", ST("200", 2), true)
want("the second, already at 300", ST("300", 2), false)
want("the last at 300", ST("300", 3), true)
want("his story not known: the game's own way", ST(nil, 1), true)
return #bad == 0 and "PASS all" or ("FAIL " .. table.concat(bad, "; "))
