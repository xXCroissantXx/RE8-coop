-- t_body_tell.lua (dev, no game: ruletest.py enemies t_body_tell): the host says where the doll with one body is when a guest's story has her elsewhere, at most
-- once a second; a word that fell within that second is made up for (bots 2026-12-28: the guest's two moves came 0.25 s apart, the second was never
-- answered, and each game had her at another spot for good). Fake spawn points, the clock given.
local E, bad, n, sent = coop8_enemies, {}, 0, {}
if not E.tell_where or not E.tell_late then return "FAIL not there yet" end
local function is(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) .. ", want " .. tostring(want) end end
local live, tracked, say, told = E.live, E.tracked, coop8_send_event, E.told_t
coop8_send_event = function(m) sent[#sent + 1] = m end
local host, bodies = E.hosts, E.bodies_of
local role = true
E.hosts = function() return role end E.bodies_of = function() return 1 end
local function at(id, spawned) return { inst = {}, info = { call = function(_, m) if m == "get_isSpawned" then return spawned ~= false end end } } end
local A, B = "t/em1800_SpawnInfo_016", "t/em1800_SpawnInfo_017"
E.late_t = 0
E.live, E.tracked, E.told_t, E.said = { [A] = at(A) }, {}, -100, { em1800 = A }
E.tell_where(A, 10.0) is("first wrong move: answered", sent[1], "espawn " .. A) is("... once", #sent, 1)
E.tell_late(10.1) is("nothing owed", #sent, 1)
E.tell_where(A, 10.25) is("second, 0.25 s later: not yet", #sent, 1)
E.tell_late(10.5) is("... nor in the same second", #sent, 1)
E.tell_late(11.1) is("... then it is", sent[2], "espawn " .. A)
E.tell_late(12.5) is("... once", #sent, 2)
E.tell_where(A, 13.0) E.tell_where(A, 13.2) E.live = { [B] = at(B) }
E.tell_late(14.3) is("she has moved on meanwhile: where she is now", sent[4], "espawn " .. B)
E.tell_where(B, 16.0) E.tell_where(B, 16.2) E.live = {} E.tell_late(17.3) is("not out just now: waits", #sent, 5)
E.live = { [A] = at(A) } E.tell_late(17.8) is("... and said when she is", sent[6], "espawn " .. A)
-- (bots 2026-12-28) an older request still in the game's queue brought her out where nobody was told: the host says so by itself
sent = {} E.said = { em1800 = B } E.live = { [A] = at(A) }
E.tell_late(20.0) is("out where nobody was told: said", sent[1], "espawn " .. A) E.tell_late(22.0) is("... once", #sent, 1)
E.live = { [A] = at(A), [B] = { inst = nil, info = { call = function() return true end } } } E.tell_late(24.0) is("a spot she was suspended at isn't one", #sent, 1)
role = false E.live = { [B] = at(B) } E.tell_late(26.0) is("a guest says nothing", #sent, 1) role = true
E.bodies_of = function() return 8 end E.tell_late(28.0) is("nor a kind with more bodies", #sent, 1)
E.bodies_of = function() return 1 end
-- (review 2026-12-29, seen in the bots' logs: 015 said, then 014, where she had just been, 8 ms later) the host has just taken a guest's word and
-- put her away at A; the game does that later, so A still has her: not said while another spot is being asked, or waits
local retry, pend = E.spawn_retry, E.pending_spawn
sent = {} E.said = { em1800 = B } E.live = { [A] = at(A), [B] = at(B, false) } E.live[B].inst = nil
E.spawn_retry, E.pending_spawn = { [B] = { n = 0, t = 30.0 } }, {}
E.tell_late(30.01) is("just asked to B: A, where she was, isn't said", #sent, 0) E.tell_late(34.0) is("... nor while it is asked", #sent, 0)
E.spawn_retry = {} E.tell_late(35.0) is("... given up: where she is", sent[1], "espawn " .. A)
sent = {} E.said = { em1800 = B } E.pending_spawn = { [B] = 40.0 } E.tell_late(40.5) is("a waiting word counts too", #sent, 0)
E.tell_late(61.0) is("... for 20 s: one for a spot not loaded here stays longer", sent[1], "espawn " .. A)
sent = {} E.said = { em1800 = B } E.pending_spawn = {} E.spawn_retry = { [A] = { n = 0, t = 70.0 }, ["t/em1600_SpawnInfo_001"] = { n = 0, t = 70.0 } }
E.tell_late(70.5) is("its own spot asked, or another kind's: said", sent[1], "espawn " .. A)
local ok = pcall(E.say_spot, "t/odd_name") is("a point with an odd name", ok, true)
E.spawn_retry, E.pending_spawn = retry, pend
E.live, E.tracked, coop8_send_event, E.told_t, E.said, E.hosts, E.bodies_of = live, tracked, say, told, {}, host, bodies
return #bad == 0 and "PASS " .. n .. " checks" or "FAIL " .. table.concat(bad, "; ")
