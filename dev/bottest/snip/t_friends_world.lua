-- t_friends_world: parties of up to 4 (2026-12-22), the world's side: who may say what, who answers whom. Friends 2 and 3
-- are made up, all in one frame (nothing is sent: the events are caught), and everything is put back.
local out, n, bad = {}, 0, 0
local function T(name, ok, more) n = n + 1 if not ok then bad = bad + 1 out[#out + 1] = "FAIL " .. name .. (more and (" (" .. tostring(more) .. ")") or "") end end
local J, now = coop8_join_state, os.clock()
local keep = { role = J.role, phase = J.phase, forced = J.forced, apart = J.friend_apart, my = coop8_my_id, id1 = coop8_slot_ids[1], last = coop8_friend_last,
    send = coop8_send_events, fake = coop8_session_fake, want = coop8_hostworld_state_table and coop8_hostworld_state_table() }
local sent = {}
coop8_send_events = function(t) for _, x in ipairs(t) do sent[#sent + 1] = x end return #t end
local function take() local s = sent sent = {} return s end
local function all_to(k, s) for _, x in ipairs(s) do if x:sub(1, 4) ~= "@>" .. k .. " " then return false, x end end return #s > 0, #s end
local seen = {}
local function spy(text, from) seen[#seen + 1] = (from or "?") .. ":" .. text end
coop8_event_handlers[#coop8_event_handlers + 1] = spy
local function heard(text) for _, x in ipairs(seen) do if x == text then return true end end return false end
local function body()
    local base = coop8_friend_last or { px = 0, py = 0, pz = 0, qx = 0, qy = 0, qz = 0, qw = 1, t = 0, seq = 1, flags = 4, yaw = 0, pitch = 0 }
    local function sample(dx) local s = {} for k, v in pairs(base) do s[k] = v end s.px, s.recv = base.px + dx, now return s end
    -- with one friend nothing changes
    T("one friend: plain text", coop8_to(1, "x") == "x" and coop8_to(nil, "x") == "x", coop8_to(1, "x"))
    T("one friend: not many", coop8_many_friends() == false)
    coop8_slots_take({ [1] = coop8_slot_ids[1] or "100", [2] = "200", [3] = "300" })
    coop8_friend_last = sample(1)
    for k = 2, 3 do local was = coop8_use(k) coop8_friend_last = sample(k * 10) coop8_use(was) end
    T("three friends here", #coop8_friends_here(now) == 3, #coop8_friends_here(now))
    T("an address each", coop8_to(3, "x") == "@>3 x" and coop8_to(1, "x") == "@>1 x")
    T("the nearest", coop8_nearest_friend(now, base.px + 19, base.py, base.pz) == 2, coop8_nearest_friend(now, base.px + 19, base.py, base.pz))
    -- a guest: friend 1 is the host
    J.forced, J.role, J.phase = "joiner", "guest", nil
    take() seen = {}
    coop8_ev_dispatch("@2 storyask") coop8_ev_dispatch("@3 goalsask") coop8_ev_dispatch("@2 joinwhere") coop8_ev_dispatch("@2 worldask 1 1")
    T("a guest answers no guest", #take() == 0 and #seen == 0, #seen)
    coop8_ev_dispatch("@2 goals 999999 zz") coop8_ev_dispatch("@2 storyat a 1") coop8_ev_dispatch("@2 edrop 1 1 0 0 0") coop8_ev_dispatch("@2 lobbystart new")
    T("a guest takes the host's word from the host alone", #seen == 0, seen[1])
    coop8_ev_dispatch("@2 doorunlock t_nodoor@0.0,0.0,0.0") coop8_ev_dispatch("@3 crate t_nocrate")
    T("the world's lines from anybody, with who", heard("2:doorunlock t_nodoor@0.0,0.0,0.0") and heard("3:crate t_nocrate"), table.concat(seen, " | "))
    -- at the menu the events come without the dispatch: another guest neither answers for the host nor is believed
    if coop8_hostworld_asks then
        local W = coop8_hostworld_asks()
        local w0, m0, q0, a0 = W.want, W.more, W.q, {}
        for k, v in pairs(W.answered or {}) do a0[k] = v end
        W.want, W.more, W.q = nil, nil, { stamp = 4242, t = os.clock() }
        take()
        coop8_hostworld_on_event("worldask 91 1", 2)
        T("menu: a guest leaves another guest's ask", W.want == nil and not (W.more and W.more[1]) and #take() == 0)
        coop8_hostworld_on_event("worldno 4242 guest", 3)
        T("menu: another guest's no is nothing", W.q.busy == nil, W.q.busy)
        coop8_hostworld_on_event("worldno 4242 loading", nil)
        T("menu: the host's is", W.q.busy == "loading", W.q.busy)
        W.want, W.more, W.q = w0, m0, q0
    end
    -- where each friend is (who can come and get us up)
    coop8_ev_dispatch("@3 chapternow Chapter7_1")
    local was3 = coop8_use(3) local ch3 = coop8_revive.friend_ch coop8_use(was3)
    T("a friend's chapter is known", ch3 == "Chapter7_1" and J.host_chapter ~= "Chapter7_1", ch3)
    if coop8_story_where_line then
        local st = {}
        T("where we are: not with one friend", coop8_story_where_line(st, false, "C1", nil) == nil)
        T("... said once", coop8_story_where_line(st, true, "C1", "a b") == "chapternow C1" and coop8_story_where_line(st, true, "C1", "a b") == nil)
        T("... again for a newcomer, and in a new chapter", coop8_story_where_line(st, true, "C1", "a b c") ~= nil and coop8_story_where_line(st, true, "C2", "a b c") == "chapternow C2")
    else T("coop8_story_where_line", false, "missing") end
    local hc = J.host_chapter
    coop8_ev_dispatch("@2 chapter Chapter1 Chapter9")
    T("another guest's chapter isn't the host's", J.host_chapter == hc, J.host_chapter)
    coop8_my_id = "250"
    T("two at once: the host's stands", coop8_wins_over(1) == false)
    T("two guests: the lower id's", coop8_wins_over(2) == false and coop8_wins_over(3) == true)
    coop8_my_id = "1000"
    T("ids by their size", coop8_wins_over(3) == false)
    -- the host
    J.forced, J.role = "host", "host"
    T("the host's stands", coop8_wins_over(1) and coop8_wins_over(2) and coop8_wins_over(3))
    take() seen = {}
    coop8_ev_dispatch("@2 storyask")
    local s = take()
    T("the host answers the guest who asked", all_to(2, s))
    coop8_ev_dispatch("@3 joinwhere") s = take()
    T("... whichever", all_to(3, s))
    coop8_slot_hello[2], coop8_slot_hello[3] = nil, nil
    coop8_ev_dispatch("@3 hello") s = take()
    local world = false
    for _, x in ipairs(s) do if x:find("^@>3 flowsync ") or x:find("^@>3 chapternow ") then world = true end end
    T("a hello: the whole state, to them alone", all_to(3, s) and world, #s)
    coop8_ev_dispatch("@3 hello")
    T("... not twice in 10 s", #take() == 0)
    coop8_ev_dispatch("@3 joinsync")
    T("... but when they ask", #take() > 0)
    coop8_ev_dispatch("@2 joinbehind Chapter1")
    local a2, a3, a1 = coop8_use(2) and coop8_join_state.friend_apart, nil, nil
    coop8_use(3) a3 = coop8_join_state.friend_apart
    coop8_use(1) a1 = coop8_join_state.friend_apart
    T("in another chapter: that one", a2 == true and not a3 and a1 == keep.apart, tostring(a2) .. tostring(a3) .. tostring(a1))
    -- the world check: each guest on its own
    local CK = coop8_check
    if CK.census_t > 0 and coop8_check_mode() ~= "off" then
        CK.outq = {}
        local d1 = CK.diff
        coop8_ev_dispatch("@2 wsum 0:1 1:2 s:5 c:ChapterX")
        T("the check answers the guest who asked", all_to(2, CK.outq))
        T("its differences are kept apart", CK.diff == d1 and coop8_slot_data.check[2] and coop8_slot_data.check[2].diff ~= d1 and coop8_slot_data.check[2].friend_chapter == "ChapterX"
            and CK.friend_chapter ~= "ChapterX", tostring(CK.friend_chapter))
        CK.outq = {}
    end
    -- the host's world: every guest in turn
    if coop8_hostworld_asks then
        local W = coop8_hostworld_asks()
        local w0, m0 = W.want, W.more
        W.want, W.more = nil, nil
        coop8_ev_dispatch("@2 worldask 77 1") coop8_ev_dispatch("@3 worldask 77 1") coop8_ev_dispatch("@3 worldask 78 1")
        T("a world for each guest, the newest ask of each", W.want and W.want.k == 2 and W.more and #W.more == 1 and W.more[1].k == 3 and W.more[1].stamp == "78",
            W.want and W.more and (W.want.k .. " " .. #W.more .. " " .. tostring(W.more[1] and W.more[1].stamp)))
        W.want, W.more = w0, m0
    else T("coop8_hostworld_asks", false, "missing") end
    -- two down, the third leaves: not 90 s on the ground
    if coop8_revive_up_seen then
        T("one friend: never in play", coop8_revive_up_seen(nil, false, 5, 100) == 100)
        T("a party: since when nobody could come", coop8_revive_up_seen(true, false, 5, 100) == 5 and coop8_revive_up_seen(true, true, 5, 100) == 100
            and coop8_revive_give_up(50, 100 - coop8_revive_up_seen(true, false, 55, 100)) ~= nil and coop8_revive_give_up(50, 0) == nil)
    else T("coop8_revive_up_seen", false, "missing") end
    -- two guests change a door at once: the host decides as they do
    if coop8_guests_crossed then
        T("crossed: the lower id's stands", coop8_guests_crossed(3, 2, 0.5) == true and coop8_guests_crossed(2, 3, 0.5) == false)
        T("... not later, nor one's own", coop8_guests_crossed(3, 2, 2.5) == false and coop8_guests_crossed(2, 2, 0.1) == false and coop8_guests_crossed(2, nil, 0.1) == false)
    else T("coop8_guests_crossed", false, "missing") end
    -- a page of names
    local page, picked = nil, nil
    coop8_menu_which_friend(function(p) page = p end, function() end, "Who?", "", function(k) picked = k end)
    local lines = page and page.build() or {}
    if lines[2] then lines[2].run() end
    T("which friend: a line each and Back", #lines == 4 and picked == 2, #lines .. " " .. tostring(picked))
    T("a full session", coop8_lobby_is_full("2/2") and coop8_lobby_is_full("4/4") and not coop8_lobby_is_full("2/4") and not coop8_lobby_is_full("-"))
    -- they leave
    coop8_slots_take({ [1] = coop8_slot_ids[1] })
    -- another player as friend 1: nothing of the old one's stays
    local id1 = coop8_slot_ids[1]
    if TFW_NO_SWAP1 ~= true then
        local R, hp, down = coop8_revive, coop8_revive.friend_hp, coop8_revive.friend_down
        R.friend_hp, R.friend_down, J.friend_apart = 0.31, true, true
        coop8_slots_take({ [1] = "990011" })
        T("friend 1 is another: their things start afresh", R.friend_hp ~= 0.31 and not R.friend_down and not J.friend_apart and coop8_slot == 1,
            tostring(R.friend_hp) .. " " .. tostring(R.friend_down) .. " " .. tostring(J.friend_apart))
        coop8_slots_take({ [1] = id1 })
        R.friend_hp, R.friend_down = hp, down
    end
    T("gone: one friend again", not coop8_many_friends() and coop8_to(1, "x") == "x" and coop8_slot_data.join[2] == nil)
end
local ok, err = pcall(body)
if coop8_slot ~= 1 then coop8_use(1) end
pcall(coop8_slots_take, { [1] = coop8_slot_ids[1] })
for i = #coop8_event_handlers, 1, -1 do if coop8_event_handlers[i] == spy then table.remove(coop8_event_handlers, i) end end
J.role, J.phase, J.forced, J.friend_apart = keep.role, keep.phase, keep.forced, keep.apart
coop8_my_id, coop8_slot_ids[1], coop8_friend_last, coop8_send_events = keep.my, keep.id1, keep.last, keep.send
if not ok then return "FAIL error: " .. tostring(err) .. " after " .. n end
return (bad == 0 and "PASS " .. n or "FAIL " .. bad .. " of " .. n) .. " " .. table.concat(out, "; ")
