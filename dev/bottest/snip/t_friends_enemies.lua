-- t_friends_enemies: parties of up to 4 (2026-12-22), who runs an enemy when there is more than one friend: the host's
-- rule (pure), its word to the others, and what a guest does with lines from a friend who doesn't run it. Friends 2 and 3
-- are made up in one frame, nothing is sent, everything is put back.
local out, n, bad = {}, 0, 0
local function T(name, ok, more) n = n + 1 if not ok then bad = bad + 1 out[#out + 1] = "FAIL " .. name .. (more ~= nil and (" (" .. tostring(more) .. ")") or "") end end
local A = coop8_enemies_assign
if type(A) ~= "function" then return "FAIL coop8_enemies_assign missing" end
-- the rule
local r = {}
T("the nearest at first", A(r, { [0] = { d = 9 }, [1] = { d = 4 }, [2] = { d = 6 } }, 100) and r.cur == 1, r.cur)
T("nobody new: no change", A(r, { [0] = { d = 9 }, [1] = { d = 4, heard = 100 }, [2] = { d = 3.9 } }, 100.2) == false and r.cur == 1)
local ps = { [0] = { d = 9 }, [1] = { d = 12, heard = 101 }, [2] = { d = 2 } }
T("clearly nearer: not at once", A(r, ps, 101) == false and r.cur == 1)
ps[1].heard = 104
T("... but when it holds", A(r, ps, 104) and r.cur == 2, r.cur)
r.claim = { who = 0, t = 104.5 }
ps[2].heard = 104.5
T("who hurt it", A(r, ps, 104.6) and r.cur == 0, r.cur)
T("... for a while", A(r, ps, 108) == false and r.cur == 0)
T("... then the nearest again", (A(r, ps, 112) or A(r, ps, 116)) and r.cur == 2, r.cur)
ps[2].held, ps[2].heard = true, 116
r.claim = { who = 1, t = 116 }
T("a grab plays out where it began", A(r, ps, 116.5) == false and r.cur == 2)
ps[2].held, ps[2].down = false, true
r.claim = nil
T("one who is down runs nothing", A(r, ps, 117) and r.cur == 0, r.cur)
ps[0] = nil
T("the host without it: another", A(r, ps, 118) and r.cur == 1, r.cur)
T("everybody down or gone: as it was", A(r, { [1] = { d = 1, down = true } }, 118.1) == false and r.cur == 1)
r = {}
ps = { [1] = { d = 2 }, [2] = { d = 9, heard = 200 } }
A(r, ps, 200)
T("no lines from the runner: not at once", A(r, ps, 201) == false and r.cur == 1)
ps[2].heard = 203
T("... passed over", A(r, ps, 203) and r.cur == 2, r.cur)
ps[2].heard = 206
T("... and not asked again at once", A(r, ps, 206) == false and A(r, ps, 209) == false and r.cur == 2)
ps[2].heard = 216
T("... but later", A(r, ps, 214) == false and A(r, ps, 217) and r.cur == 1, r.cur)
-- the word, and the lines
local E, J, now = coop8_enemies, coop8_join_state, os.clock()
local keep = { role = J.role, phase = J.phase, forced = J.forced, my = coop8_my_id, send = coop8_send_events, last = coop8_friend_last, own = E.own, asg = E.asg, heard = E.heard }
local sent = {}
coop8_send_events = function(t) for _, x in ipairs(t) do sent[#sent + 1] = x end return #t end
local function body()
    local ID = "t_none/em1240_t"
    local pp1 = {}
    T("one friend: everything is their word", E.line_turn(ID, nil, 1, now) and E.line_turn(ID, pp1, 1, now) and pp1.from == nil)
    coop8_slots_take({ [1] = coop8_slot_ids[1] or "100", [2] = "200", [3] = "300" })
    E.own, E.asg, E.heard = {}, {}, {}
    -- a guest
    J.forced, J.role, J.phase, coop8_my_id = "joiner", "guest", nil, "250"
    T("nobody said: not followed", E.line_turn(ID, nil, 1, now) == false and E.runner(ID) == nil)
    coop8_ev_dispatch("@2 eown " .. ID .. " 200")
    T("another guest's word is nothing", E.own[ID] == nil)
    coop8_ev_dispatch("eown " .. ID .. " 200")
    T("the host's word", E.runner(ID) == 2 and E.line_turn(ID, nil, 2, now) and not E.line_turn(ID, nil, 1, now) and not E.line_turn(ID, nil, 3, now), E.runner(ID))
    local pp = { from = 2, lines = { 1 }, off = { 1, 1, 1 } }
    coop8_ev_dispatch("eown " .. ID .. " 300")
    T("handed on: the old one's lines no more", not E.line_turn(ID, pp, 2, now) and pp.from == 2 and pp.lines ~= nil)
    T("... the new one's afresh", E.line_turn(ID, pp, 3, now) and pp.from == 3 and pp.lines == nil and pp.off == nil and pp.taken == now)
    coop8_ev_dispatch("eown " .. ID .. " host")
    T("the host's own", E.runner(ID) == 1)
    coop8_ev_dispatch("eown " .. ID .. " 250")
    T("ours", E.runner(ID) == 0 and not E.line_turn(ID, nil, 1, now))
    -- the host lists a new friend first: its word comes while we still have one friend (review 2026-12-22)
    coop8_slots_take({ [1] = coop8_slot_ids[1] })
    E.own_pass(os.clock())
    coop8_ev_dispatch("eown " .. ID .. " 300")
    E.own_pass(os.clock())
    coop8_slots_take({ [1] = coop8_slot_ids[1], [2] = "200", [3] = "300" })
    T("a word that came before the friend it is about", E.runner(ID) == 3, E.runner(ID))
    -- the host
    J.forced, J.role = "host", "host"
    E.own, E.asg = {}, {}
    coop8_ev_dispatch("@3 eaggro " .. ID)
    T("a hit is a request to the host", E.asg[ID] and E.asg[ID].claim and E.asg[ID].claim.who == 3)
    T("a fresh one stands", E.claim(ID, 2, os.clock()) == false and E.asg[ID].claim.who == 3)
    E.hear({ "e " .. ID .. " 1.0 2.0 3.0 0 0 0 1 1 1 0 1 5", "ep " .. ID .. " 0" }, 3, os.clock())
    T("who sends lines is noted", E.heard[ID] and E.heard[ID][3] and E.heard[ID][3].x == 1 and E.heard[ID][3].held == true)
    local s0 = coop8_friend_last or { px = 0, py = 0, pz = 0, qx = 0, qy = 0, qz = 0, qw = 1, t = 0, seq = 1, flags = 4, yaw = 0, pitch = 0 }
    local was = coop8_use(3)
    local s = {} for k, v in pairs(s0) do s[k] = v end
    s.px, s.py, s.pz, s.recv = 1, 2, 3, coop8_frame_clock()
    coop8_friend_last = s
    coop8_use(was)
    sent = {}
    E.assign_all(os.clock(), false)
    T("the host says it to everybody", E.asg[ID].cur == 3 and sent[1] == "eown " .. ID .. " 300", tostring(E.asg[ID].cur) .. " " .. tostring(sent[1]))
    sent = {}
    E.assign_all(os.clock(), false)
    T("... once", #sent == 0, sent[1])
    coop8_slots_take({ [1] = coop8_slot_ids[1], [2] = "200" })
    T("they left: nobody's", E.asg[ID].cur == nil and E.asg[ID].claim == nil)
end
local ok, err = pcall(body)
if coop8_slot ~= 1 then coop8_use(1) end
pcall(coop8_slots_take, { [1] = coop8_slot_ids[1] })
J.role, J.phase, J.forced = keep.role, keep.phase, keep.forced
coop8_my_id, coop8_send_events, coop8_friend_last = keep.my, keep.send, keep.last
E.own, E.asg, E.heard = {}, {}, {}
if not ok then return "FAIL error: " .. tostring(err) .. " after " .. n end
return (bad == 0 and "PASS " .. n or "FAIL " .. bad .. " of " .. n) .. " " .. table.concat(out, "; ")
