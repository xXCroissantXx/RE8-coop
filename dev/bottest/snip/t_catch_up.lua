-- t_catch_up.lua (dev test, instant): the guest keeps up with the host's story (owner 2026-12-05: "there may be a
-- story flag being missed ... an auto catch up feature so the friend is always on the same page as the host").
-- 1. "Catch up to the host" (coop8_join_catch_up): a guest becomes a joiner again - the join's catch-up: the host's
--    chapter, every story step it has ("joinsync"), then to the host's side - and a host or a game without roles
--    can't; the line is on the co-op menu (F9) and on the Session page for a guest only, and the Session page keeps
--    to the pause list's rows.
-- 2. On its own: a guest asks the host where its story is ("storyask") every STORY_ASK_EVERY s while nothing is
--    going on (in play, nothing of the story waiting, no cutscene), and less often while the answer leaves it behind
--    on the same steps; the host answers with its chapter and the steps of its chapter's story flows ("chapternow",
--    "storyat"), and the guest hands the story module only the steps it is behind on (a flow loaded here, at an
--    earlier node), forward only like the join's: the host's old chapters' flows would hold its queue up to 60 s each.
local J = coop8_join_state
if not (J and coop8_join_catch_up and coop8_join_story_due and coop8_join_story_asked and coop8_story_sync_lines
    and coop8_story_take and coop8_join_on_event) then
    return "FAIL coop8_join_catch_up / coop8_join_story_due / coop8_join_story_asked / coop8_story_sync_lines / coop8_story_take missing"
end
local keep = { role = J.role, phase = J.phase, t = J.t, host_chapter = J.host_chapter, host_flows = J.host_flows,
    rounds = J.rounds, ask_t = J.ask_t, msg = J.msg, msg_t = J.msg_t, story_ask_t = J.story_ask_t,
    story_every = J.story_every, story_behind = J.story_behind }
local real_send, real_sends = coop8_send_event, coop8_send_events
local sent = {}
coop8_send_event = function(text) sent[#sent + 1] = text return true end
coop8_send_events = function(texts) for _, t in ipairs(texts) do sent[#sent + 1] = t end return #texts end
local bad = {}
local function has(list, pat) for _, t in ipairs(list) do if tostring(t):find(pat) then return true end end return false end
local function labels(lines)
    local out = {}
    for _, l in ipairs(lines or {}) do
        local lab = l.label
        if type(lab) == "function" then lab = lab() end
        out[#out + 1] = tostring(lab)
    end
    return out
end
local ok, err = pcall(function()
    local now = os.clock()
    -- 1. the button
    J.role, J.phase = "host", nil
    sent = {}
    if coop8_join_catch_up(now) ~= false or J.role ~= "host" or has(sent, "^joinsync$") then bad[#bad + 1] = "a host caught up" end
    J.role = nil
    if coop8_join_catch_up(now) ~= false or J.role ~= nil then bad[#bad + 1] = "a game without roles caught up" end
    J.role = "guest"
    sent = {}
    if coop8_join_catch_up(now) ~= true or J.role ~= "joiner" or J.phase ~= "wait_chapter" or not has(sent, "^joinsync$") then
        bad[#bad + 1] = "the guest's catch-up: role " .. tostring(J.role) .. ", phase " .. tostring(J.phase) .. ", sent [" .. table.concat(sent, ",") .. "]"
    end
    J.role, J.phase = "guest", nil
    local f9 = {}
    for _, it in ipairs(coop8_menu_items_now and coop8_menu_items_now() or {}) do f9[#f9 + 1] = it.label end
    if not has(f9, "^Catch up to the host$") then bad[#bad + 1] = "F9 menu of a guest: no Catch up line [" .. table.concat(f9, ",") .. "]" end
    local ses = labels(coop8_lobby_session_lines and coop8_lobby_session_lines("pmenu"))
    if not has(ses, "^Catch up to the host$") then bad[#bad + 1] = "Session page of a guest: no Catch up line [" .. table.concat(ses, ",") .. "]" end
    if #ses > 5 then bad[#bad + 1] = "Session page of a guest: " .. #ses .. " lines (5 + Back at most)" end
    J.role = "host"
    f9 = {}
    for _, it in ipairs(coop8_menu_items_now and coop8_menu_items_now() or {}) do f9[#f9 + 1] = it.label end
    if has(f9, "^Catch up to the host$") then bad[#bad + 1] = "F9 menu of the host has the Catch up line" end
    if has(labels(coop8_lobby_session_lines and coop8_lobby_session_lines("pmenu")), "^Catch up to the host$") then
        bad[#bad + 1] = "Session page of the host has the Catch up line"
    end
    -- 2. the guest's own asking: when (pure) ...
    local function due(case, want, role, quiet, last, every, t)
        local R = { role = role, story_ask_t = last, story_every = every }
        local got = coop8_join_story_due(R, t, quiet)
        if got ~= want then bad[#bad + 1] = case .. " (" .. tostring(got) .. ")" end
    end
    due("guest, quiet, never asked: asks", true, "guest", true, nil, nil, 100)
    due("guest, quiet, asked 30 s ago: not yet", false, "guest", true, 70, nil, 100)
    due("guest, quiet, asked 100 s ago: asks", true, "guest", true, 0, nil, 100)
    due("guest, busy (a scene, a step waiting): not now", false, "guest", false, nil, nil, 100)
    due("host: never", false, "host", true, nil, nil, 100)
    due("joiner (the join asks itself): never", false, "joiner", true, nil, nil, 100)
    due("guest left behind twice (every 360 s), 200 s ago: not yet", false, "guest", true, 0, 360, 200)
    -- ... the host's answer: its chapter, then its chapter's story flows, nothing else
    local lines = coop8_story_sync_lines()
    local ch = coop8_current_chapter and coop8_current_chapter()
    if lines[1] ~= "chapternow " .. tostring(ch) then bad[#bad + 1] = "story lines start " .. tostring(lines[1]) .. " (chapter " .. tostring(ch) .. ")" end
    for i = 2, #lines do
        local name = lines[i]:match("^storyat (%S+) %S+$")
        local a, b = (name or ""):match("^c0?(%d+)_(%d)_")
        if not a then a = (name or ""):match("^c0?(%d+)_") end
        local fch = a and ("Chapter" .. a .. (b and ("_" .. b) or "")) or nil
        if not name or fch ~= ch then bad[#bad + 1] = "story line " .. lines[i] .. " (not a step of " .. tostring(ch) .. ")" break end
    end
    if #lines < 2 then bad[#bad + 1] = "story lines: " .. #lines .. " (no flow of " .. tostring(ch) .. ")" end
    J.role = "host"
    sent = {}
    for _, h in ipairs(coop8_event_handlers or {}) do pcall(h, "storyask") end
    if table.concat(sent, "|") ~= table.concat(lines, "|") then
        bad[#bad + 1] = "the host's answer to storyask: [" .. table.concat(sent, ",") .. "]"
    end
    -- ... which the guest hands on only where it is behind, on a flow loaded here
    local real_take = coop8_story_take
    local took = {}
    coop8_story_take = function(name, node) took[#took + 1] = name .. " " .. node return true end
    local fname, fnode = nil, nil
    for n, v in pairs(coop8_story_flows and coop8_story_flows() or {}) do if tonumber(v) then fname, fnode = n, tonumber(v) break end end
    if fname then
        J.role = "guest"
        coop8_join_on_event("storyat " .. fname .. " " .. (fnode + 100))
        coop8_join_on_event("storyat " .. fname .. " " .. fnode)
        coop8_join_on_event("storyat c99_9_NotHere 500")
        J.role = "host"
        coop8_join_on_event("storyat " .. fname .. " " .. (fnode + 200))
        if table.concat(took, ",") ~= fname .. " " .. (fnode + 100) then
            bad[#bad + 1] = "the guest handed on [" .. table.concat(took, ",") .. "] (want only " .. fname .. " " .. (fnode + 100) .. ")"
        end
    else
        bad[#bad + 1] = "no story flow loaded here"
    end
    coop8_story_take = real_take
    -- ... and the story module queues such a step once (a flow at its node: gone again at the next look)
    if fname then
        local n0 = coop8_story_pending_count()
        local t1 = coop8_story_take(fname, tostring(fnode))
        local t2 = coop8_story_take(fname, tostring(fnode))
        local n1 = coop8_story_pending_count()
        if not (t1 == true and t2 == false and n1 == n0 + 1) then
            bad[#bad + 1] = "coop8_story_take: " .. tostring(t1) .. "/" .. tostring(t2) .. ", waiting " .. n0 .. " -> " .. n1
        end
    end
    -- ... and backs off while the answer leaves it behind on the same steps
    local R = { role = "guest", host_flows = { c02_1_Test = "500" } }
    local mine = { c02_1_Test = "300" }
    coop8_join_story_asked(R, 10, mine)
    local e1 = R.story_every
    coop8_join_story_asked(R, 110, mine)
    local e2 = R.story_every
    R.host_flows = { c02_1_Test = "600" }
    coop8_join_story_asked(R, 210, mine)
    local e3 = R.story_every
    if not (e2 > e1 and e3 == e1) then bad[#bad + 1] = "back-off: every " .. tostring(e1) .. " -> " .. tostring(e2) .. " -> " .. tostring(e3) end
    -- ... and when a due ask waits, the log says why (the first live run on the bots, 2026-12-05: the guest asked 4 min
    -- after the miss instead of within 90 s, and nothing said what held it): the first thing holding it, in the order
    -- the ask checks them; said once per reason after 60 s of waiting, and once when it is free again
    if not (coop8_join_story_hold and coop8_join_story_hold_note) then
        bad[#bad + 1] = "coop8_join_story_hold / coop8_join_story_hold_note missing"
    else
        local function hold(case, want, c)
            local got = coop8_join_story_hold(c)
            if (want == nil) ~= (got == nil) or (want and not tostring(got):find(want, 1, true)) then
                bad[#bad + 1] = "hold: " .. case .. " (" .. tostring(got) .. ")"
            end
        end
        hold("quiet", nil, { here = true, play = true, settled = true, pending = 0, event = false })
        hold("the host's samples stopped", "the host's game isn't sending", { here = false, play = false, settled = false, pending = 0, event = false })
        hold("a load", "not in play", { here = true, play = false, settled = false, pending = 0, event = false })
        hold("just loaded", "settling", { here = true, play = true, settled = false, pending = 0, event = false })
        hold("2 steps queued", "2 story steps waiting", { here = true, play = true, settled = true, pending = 2, event = false })
        hold("a cutscene", "a scene is running", { here = true, play = true, settled = true, pending = 0, event = true })
        local H, notes = {}, {}
        local function hold_for(t0, t1, reason)          -- checked every second, as every frame while an ask is due
            for t = t0, t1 do
                local n = coop8_join_story_hold_note(H, t, reason)
                if n then notes[#notes + 1] = n end
            end
        end
        hold_for(0, 94, "a scene is running")           -- held from 0: says why at 60 s
        hold_for(95, 99, "not in play")                 -- another reason: said once too
        hold_for(100, 109, "a scene is running")        -- said already in this hold
        hold_for(110, 129, nil)                         -- free: says so, once
        hold_for(130, 160, "a scene is running")        -- a new hold: 60 s again before a note
        hold_for(161, 161, nil)                         -- free, nothing said in that hold: nothing to say
        hold_for(200, 210, "a scene is running")        -- not checked for a while (not a guest, or just asked):
        hold_for(400, 470, "a scene is running")        -- a new hold from 400
        local want = { "story check held 60 s: a scene is running", "story check held 95 s: not in play",
            "story check free again after 110 s (held by: a scene is running, not in play)",
            "story check held 60 s: a scene is running" }
        if table.concat(notes, " | ") ~= table.concat(want, " | ") then
            bad[#bad + 1] = "hold notes: [" .. table.concat(notes, " | ") .. "]"
        end
    end
end)
coop8_send_event, coop8_send_events = real_send, real_sends
for k, v in pairs(keep) do J[k] = v end
if not ok then return "FAIL error: " .. tostring(err) end
if #bad > 0 then return "FAIL " .. table.concat(bad, "; ") end
return "PASS guest catch-up: button (F9, Session page), host refuses; asks on its own when quiet, backs off, logs a long hold; host answers story only"
