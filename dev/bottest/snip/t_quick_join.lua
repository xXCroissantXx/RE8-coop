-- t_quick_join.lua (bot test, 2026-11-29): Quick join and Search sessions through a stand-in for CoopNet's search
-- (coop8_sessions_fake) and a recorder for the commands (nothing goes to Steam). Any copy; uses the F9 menu's page
-- stack (opened for the test, put back after). Answers "running", then TQJ.result:
--   the no-session lines start: Quick join, Search sessions, Host a session, Invites
--   Search sessions shows 8 found sessions 3 at a time (More... 1-3 of 8, 4-6, 7-8, then 1-3 again; Join with a
--     code has a line since 2026-12-26); 4 fit without More
--   Quick join: "Looking for a session..." while searching; then it joins the first open session (a full friend's one
--     skipped) and leaves its page; none open: "No open sessions right now" and nothing joined; its page left before
--     the results: nothing joined; already in a session: nothing joined
--   (review 2026-11-29) friends' sessions listed while the search runs: Back still on the page; fewer sessions found
--     while on page 2: from the first again
local M = coop8_menu_state
if not (coop8_lobby_pages and coop8_lobby_pages.quick and M and coop8_menu_open_page) then return "FAIL: scripts missing" end
local function labels(lines)
    local t = {}
    for _, l in ipairs(lines) do
        local lab = type(l.label) == "function" and l.label() or l.label
        local val = type(l.value) == "function" and l.value() or l.value
        t[#t + 1] = tostring(lab) .. (val and ("=" .. tostring(val)) or "")
    end
    return t
end
local function sess(i, kind, members)
    return { lobby = tostring(109775241000000100 + i), kind = kind, host_id = tostring(i), members = members, mode = "fps",
        chapter = "Chapter " .. i, host_name = "Host" .. i }
end
local function sent_join()
    for _, s in ipairs(TQJ.sent) do if s:find("^session join ") then return s end end
    return nil
end
-- the lobby's own coop8_net_command (an earlier run's stub left in place is not it; the lobby reloaded since: its new one)
local real = coop8_net_command
if TQJ_STUB and real == TQJ_STUB then real = TQJ.real end
TQJ = { sent = {}, bad = {}, real = real, was_open = M.open, was_stack = M.stack }
local bad = TQJ.bad
TQJ_STUB = function(text) TQJ.sent[#TQJ.sent + 1] = text return true end
coop8_net_command = TQJ_STUB
coop8_session_fake = { state = "none", type = "-", lobby = "-", owner = "-", owner_name = "-", peer = "-", members = 0, error = "-" }
coop8_invites_fake = {}

-- the lines
local t = {}
-- (2026-12-18) a guest's own lines (v0.5.12+) come first, by design: left out of the order check
for _, l in ipairs(labels(coop8_lobby_session_lines("pause"))) do
    if l ~= "Catch up to the host" and l ~= "Load the host's world" then t[#t + 1] = l end
end
if not (t[1] == "Quick join" and t[2] == "Search sessions" and t[3] == "Host a session" and t[4] == "Invites=none") then
    bad[#bad + 1] = "lines: " .. table.concat(t, ", ")
end

-- Search sessions: pages of 3 with More..., 4 without
local eight = {}
for i = 1, 8 do eight[i] = sess(i, i <= 2 and "friend" or "public", "1/2") end
coop8_sessions_fake = { state = "done", raw = 8, list = eight }
local fp = coop8_lobby_pages.find("pause", 7)
fp.on_show()
t = labels(fp.build())
if not (#t == 7 and t[1] == "Host1 - Chapter 1=friend" and t[3] == "Host3 - Chapter 3=public" and t[4] == "More...=1-3 of 8"
        and t[5] == "Join with a code" and t[6] == "Search again" and t[7] == "Back") then bad[#bad + 1] = "page 1: " .. table.concat(t, ", ") end
fp.build()[4].run(os.clock())
t = labels(fp.build())
if not (t[1] == "Host4 - Chapter 4=public" and t[3] == "Host6 - Chapter 6=public" and t[4] == "More...=4-6 of 8") then
    bad[#bad + 1] = "page 2: " .. table.concat(t, ", ")
end
fp.build()[4].run(os.clock())
t = labels(fp.build())
if not (#t == 6 and t[2] == "Host8 - Chapter 8=public" and t[3] == "More...=7-8 of 8") then bad[#bad + 1] = "page 3: " .. table.concat(t, ", ") end
fp.build()[3].run(os.clock())
t = labels(fp.build())
if t[1] ~= "Host1 - Chapter 1=friend" then bad[#bad + 1] = "More after the last page: " .. t[1] end
coop8_sessions_fake = { state = "done", raw = 4, list = { sess(1, "friend", "1/2"), sess(2, "public", "1/2"),
    sess(3, "public", "1/2"), sess(4, "public", "2/2") } }
t = labels(fp.build())
if not (#t == 7 and t[4] == "Host4 - Chapter 4=full" and t[5] == "Join with a code" and t[6] == "Search again") then
    bad[#bad + 1] = "four: " .. table.concat(t, ", ")
end

-- friends' sessions while the search runs: the note, then sessions, Back still the last of seven at most
local friends = {}
for i = 1, 5 do friends[i] = sess(10 + i, "friend", "1/2") end
coop8_sessions_fake = { state = "searching", raw = 0, list = friends }
fp.on_show()
t = labels(fp.build())
if not (#t <= 7 and t[1] == "Searching..." and t[#t] == "Back") then bad[#bad + 1] = "searching with friends: " .. table.concat(t, ", ") end
-- on page 2, then only three found: from the first
coop8_sessions_fake = { state = "done", raw = 8, list = eight }
fp.on_show()
fp.build()[4].run(os.clock())                       -- More...: page 2
coop8_sessions_fake = { state = "done", raw = 3, list = { sess(1, "friend", "1/2"), sess(2, "public", "1/2"), sess(3, "public", "1/2") } }
t = labels(fp.build())
if t[1] ~= "Host1 - Chapter 1=friend" then bad[#bad + 1] = "fewer on page 2: " .. table.concat(t, ", ") end

-- Quick join (F9's page stack): searching, then a full friend's session and an open public one
M.open, M.stack = true, {}
coop8_sessions_fake = { state = "searching", raw = 0, list = {} }
local qp = coop8_lobby_pages.quick("pause", 7)
coop8_menu_open_page(qp)
t = labels(qp.build())
if t[1] ~= "Looking for a session..." then bad[#bad + 1] = "searching: " .. table.concat(t, ", ") end
coop8_sessions_fake = { state = "done", raw = 2, list = { sess(1, "friend", "2/2"), sess(2, "public", "1/2") } }
TQJ.qp, TQJ.phase, TQJ.t0 = qp, 1, os.clock()

local function finish()
    coop8_net_command = TQJ.real
    coop8_session_fake, coop8_sessions_fake, coop8_invites_fake = nil, nil, nil
    if coop8_lobby_data then coop8_lobby_data.quick = nil end
    M.open, M.stack = TQJ.was_open, TQJ.was_stack
    TQJ.result = #TQJ.bad == 0 and "PASS" or ("FAIL: " .. table.concat(TQJ.bad, "; "))
end
function TQJ.step()
    local b = TQJ.bad
    if TQJ.phase == 1 then
        local j = sent_join()
        if j ~= "session join 109775241000000102" then b[#b + 1] = "quick join sent " .. tostring(j) end
        if M.stack[#M.stack] == TQJ.qp then b[#b + 1] = "quick join: its page still shows" end
        -- none open: every session full
        TQJ.sent = {}
        coop8_sessions_fake = { state = "searching", raw = 0, list = {} }
        M.stack = {}
        TQJ.qp = coop8_lobby_pages.quick("pause", 7)
        coop8_menu_open_page(TQJ.qp)
        coop8_sessions_fake = { state = "done", raw = 1, list = { sess(3, "public", "2/2") } }
        TQJ.phase, TQJ.t0 = 2, os.clock()
    elseif TQJ.phase == 2 then
        if sent_join() then b[#b + 1] = "none open, sent " .. sent_join() end
        local first = labels(TQJ.qp.build())[1]
        if first ~= "No open sessions right now" then b[#b + 1] = "none open: " .. tostring(first) end
        -- left before the results: nothing joined
        TQJ.sent = {}
        coop8_sessions_fake = { state = "searching", raw = 0, list = {} }
        M.stack = {}                  -- (only the Quick join page: Back leaves nothing that searches again)
        TQJ.qp = coop8_lobby_pages.quick("pause", 7)
        coop8_menu_open_page(TQJ.qp)
        coop8_menu_back_page()
        coop8_sessions_fake = { state = "done", raw = 1, list = { sess(4, "public", "1/2") } }
        TQJ.phase, TQJ.t0 = 3, os.clock()
    elseif TQJ.phase == 3 then
        if sent_join() then b[#b + 1] = "left before the results, sent " .. sent_join() end
        -- already in a session: nothing joined
        TQJ.sent = {}
        coop8_session_fake = { state = "joined", type = "public", lobby = "1", owner = "2", owner_name = "Pal", peer = "-",
            members = 2, error = "-" }
        coop8_sessions_fake = { state = "searching", raw = 0, list = {} }
        M.stack = {}
        TQJ.qp = coop8_lobby_pages.quick("pause", 7)
        coop8_menu_open_page(TQJ.qp)
        coop8_sessions_fake = { state = "done", raw = 1, list = { sess(5, "public", "1/2") } }
        TQJ.phase, TQJ.t0 = 4, os.clock()
    else
        if sent_join() then b[#b + 1] = "in a session, sent " .. sent_join() end
        finish()
    end
end
if not TQJ_hooked then
    TQJ_hooked = true
    re.on_frame(function()
        if not TQJ or TQJ.result or not TQJ.t0 or os.clock() - TQJ.t0 < 1.5 then return end
        local ok, err = pcall(TQJ.step)
        if not ok then TQJ.bad[#TQJ.bad + 1] = "error: " .. tostring(err) pcall(finish) end
    end)
end
return #bad == 0 and "running (the lobby's tick)" or ("FAIL: " .. table.concat(bad, "; "))
