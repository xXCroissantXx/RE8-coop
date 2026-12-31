-- t_hide_rules.lua (dev only, no game): House Beneviento's baby and a player who hides (coop8_hide.lua)
local bad, n = {}, 0
local function ok(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": got " .. tostring(got) .. ", want " .. tostring(want) end end
if not coop8_hide_lost then return "FAIL no coop8_hide_lost" end
-- where is our player for it? "lost": hidden, and the game that runs it says it doesn't know where
ok("in the open", coop8_hide_lost({ hid = false, runs = true, lost = true }), false)
ok("hidden, the friend's game runs it", coop8_hide_lost({ hid = true, runs = false }), true)
ok("hidden, it saw us get in", coop8_hide_lost({ hid = true, runs = true, lost = false }), false)
ok("hidden, it lost us", coop8_hide_lost({ hid = true, runs = true, lost = true }), true)
ok("hidden, it attacks", coop8_hide_lost({ hid = true, runs = true, lost = true, busy = true }), false)
ok("hidden, no baby out", coop8_hide_lost({ hid = true }), true)
-- who runs it: ours d m away, the friend's; -> our distance and theirs as the usual rule should see them, and "stay": nobody changes
local a, b, stay = coop8_hide_dists(2, 10, true, false)
ok("we hid: the friend is nearer", a > b, true) ok("we hid: it may go over", stay, false)
a, b, stay = coop8_hide_dists(10, 2, false, true)
ok("the friend hid: we are nearer", a < b, true)
a, b, stay = coop8_hide_dists(3, 9, false, false)
ok("nobody hid: as it is", a .. "/" .. b .. "/" .. tostring(stay), "3/9/false")
a, b, stay = coop8_hide_dists(9, 3, true, true)
ok("both hid: it stays with whom it hunted", stay, true)
-- three and more: the same on the host's table
local ps = { [0] = { d = 2, hid = true }, [1] = { d = 12 }, [2] = { d = 5, hid = true, down = false } }
coop8_hide_players(ps, 0)
ok("the host hid: nearest in the open", ps[1].d < ps[0].d and ps[1].d < ps[2].d, true) ok("not held", ps[0].held, nil)
ps = { [0] = { d = 2, hid = true }, [1] = { d = 1, hid = true } }
coop8_hide_players(ps, 0)
ok("all hid: held where it is", ps[0].held, true)
ps = { [0] = { d = 2, hid = true }, [1] = { d = 1, down = true } }
coop8_hide_players(ps, 1)
ok("the other is down, its hunter down: not held there", ps[1].held, nil)
-- it goes away by itself only when far from everybody (the game asks only for its own player)
ok("far from both", coop8_hide_may_go({ 30, 25 }, 15), true)
ok("the friend is near", coop8_hide_may_go({ 30, 4 }, 15), false)
ok("alone", coop8_hide_may_go({ 30 }, 15), true)
ok("we are near", coop8_hide_may_go({ 3 }, 15), false)
-- the friend's word "ehide 1" is good for a while only (a lost "ehide 0")
ok("just said", coop8_hide_friend(100, 105), true) ok("old", coop8_hide_friend(100, 130), false) ok("never", coop8_hide_friend(nil, 5), false)
ok("the baby", coop8_hide_seeks("c02_3_EnemySet_DummyRose/em1380_SpawnInfo#2"), true) ok("a lycan", coop8_hide_seeks("x/em1240_SpawnInfo"), false)
-- a player in the open whose game hasn't got it out doesn't count (3-4 players)
ps = { [0] = { d = 2, hid = true }, [1] = { d = 50 } }
coop8_hide_players(ps, 0, { [1] = 100 })
ok("the only one in the open lacks it: held", ps[0].held, true) ok("and not sent away", ps[0].d, 2)
-- our own hiding counts only with a friend who knows of it (an older version runs it by distance alone: both would follow)
ok("an older friend", coop8_hide_ours(true, nil), false) ok("a friend who knows", coop8_hide_ours(true, true), true) ok("not hidden", coop8_hide_ours(false, true), false)
-- our player down in its grab: it lets go once the bite is over, asked again if it's still on them a second later
local L = coop8_hide_lets_go
local HD = coop8_hide_harder
if not HD then return "FAIL coop8_hide_harder missing" end
if HD(nil) or HD(1) or HD(2) or not HD(3) or not HD(9) then return "FAIL the harder way: only once the grab's own end came to nothing twice" end
ok("bitten, a friend stands", L({ down = 2, held = true, standing = true }), true) ok("the bite still plays", L({ down = 0.5, held = true, standing = true }), false)
ok("nobody stands: a Restart comes", L({ down = 5, held = true, standing = false }), false) ok("it isn't on them", L({ down = 5, held = false, standing = true }), false)
ok("the friend's game runs it", L({ down = 5, held = true, standing = true, copy = true }), false) ok("not down", L({ held = true, standing = true }), false)
ok("just asked", L({ down = 5, held = true, standing = true, asked = 0.4 }), false) ok("asked, and still on them", L({ down = 5, held = true, standing = true, asked = 1.2 }), true)
-- and it doesn't see a player who's down while a friend stands (it bit again within a frame or two)
local N = coop8_hide_unseen
ok("down, a friend stands", N(true, true), true) ok("down, nobody stands", N(true, false), false) ok("up", N(false, true), false)
-- Rose's mannequins (em1400) stand still while they're looked at, by any of the players
local W, F = coop8_hide_see_say, coop8_hide_see_fresh
if not (W and F and coop8_hide_stares) then return "FAIL the mannequins' rules are missing" end
ok("a mannequin", coop8_hide_stares("c10_2_3_EnemySet_01/em1400_SpawnInfo#2"), true) ok("the kind that really watches (House Beneviento)", coop8_hide_stares("c10_2_2_EnemySet/em1401_SpawnInfo#5"), true) ok("a lycan isn't one", coop8_hide_stares("x/em1240_SpawnInfo"), false) ok("nor another of the 14s", coop8_hide_stares("x/em1410_SpawnInfo"), false)
ok("first look: said", W(nil, true, 10), true) ok("never looked: silent", W(nil, false, 10), false)
ok("still looking: said again after a second", W({ on = true, t = 10 }, true, 11.2), true) ok("still looking, just said", W({ on = true, t = 10 }, true, 10.4), false)
ok("looked away just now: not yet (it may be at the picture's edge)", W({ on = true, t = 10, seen = 10.6 }, false, 10.8), false) ok("looked away: said", W({ on = true, t = 10, seen = 10.6 }, false, 11.1), true) ok("still not looking", W({ on = false, t = 10 }, false, 60), false)
ok("a fresh word stops it", F(10, 11.5), true) ok("an old one doesn't", F(10, 13.5), false) ok("none", F(nil, 5), false)
return #bad == 0 and "PASS " .. n .. " checks" or ("FAIL " .. table.concat(bad, "; "))
