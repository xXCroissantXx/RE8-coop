-- t_session_menu.lua (bot test, plan Task 6): the co-op pages' session lines for each state, through stand-ins for
-- CoopNet's files (coop8_session_fake / coop8_sessions_fake / coop8_invites_fake). Any copy. Stages (TSM_STAGE):
-- 1 = the lines (not in a session, failed, hosting, the found and invite lists), commands queued, "joined" set;
-- 2 (a second later) = the queue went out one by one, the role forced to joiner; then "none";
-- 3 (a second later) = the forced role is free again (RF7). Prints "TSM <stage> PASS" / "TSM <stage> FAIL: ...".
local stage = TSM_STAGE or 1
if type(coop8_lobby_session_lines) ~= "function" then return "TSM " .. stage .. " FAIL: coop8_lobby missing" end
local function labels(lines)
    local t = {}
    for _, l in ipairs(lines) do
        local lab = type(l.label) == "function" and l.label() or l.label
        local val = type(l.value) == "function" and l.value() or l.value
        t[#t + 1] = tostring(lab) .. (val and ("=" .. tostring(val)) or "")
    end
    return t
end
local function has(t, s) for _, x in ipairs(t) do if x == s then return true end end return false end
local bad = {}
local function base(st) return { state = st, type = "-", lobby = "-", owner = "-", owner_name = "-", peer = "-", members = 0, error = "-" } end
if stage == 1 then
    coop8_invites_fake = {}
    coop8_session_fake = base("none")
    local t = labels(coop8_lobby_session_lines("pause"))
    if not (t[1] == "Quick join" and t[2] == "Search sessions" and t[3] == "Host a session" and t[4] == "Invites=none") then bad[#bad + 1] = "none: " .. table.concat(t, ", ") end
    local root = labels(coop8_lobby_root_page().build())
    if not (has(root, "Join a friend") and root[#root] == "Back") then bad[#bad + 1] = "root: " .. table.concat(root, ", ") end
    coop8_invites_fake = { { lobby = "109775241000000001", id = "1", mode = "tps", chapter = "Chapter 2-1", name = "Pal" } }
    t = labels(coop8_lobby_session_lines("pause"))
    if not has(t, "Invites=1") then bad[#bad + 1] = "one invite: " .. table.concat(t, ", ") end
    -- a failed join shows why (RF6)
    coop8_lobby_data.last = "join"
    local f = base("failed") f.error = "the session is full"
    coop8_session_fake = f
    t = labels(coop8_lobby_session_lines("pause"))
    if t[1] ~= "Couldn't join: the session is full" then bad[#bad + 1] = "failed: " .. tostring(t[1]) end
    -- hosting
    local h = base("hosting") h.type, h.members, h.peer = "public", 2, "2"
    coop8_session_fake = h
    t = labels(coop8_lobby_session_lines("pause"))
    if t[1] ~= "Session: Public - 2/2" or not has(t, "Invite a friend") or not has(t, "Leave session") then bad[#bad + 1] = "hosting: " .. table.concat(t, ", ") end
    -- found sessions: friends first, as the file has them
    coop8_sessions_fake = { state = "done", raw = 3, list = {
        { lobby = "109775241000000002", kind = "friend", host_id = "2", members = "1/2", mode = "fps", chapter = "Chapter 3", host_name = "Pal" },
        { lobby = "109775241000000003", kind = "public", host_id = "3", members = "1/2", mode = "tps", chapter = "Chapter 2-1", host_name = "Stranger" } } }
    local fp = coop8_lobby_pages.find("pause", 7)
    t = labels(fp.build())
    if t[1] ~= "Pal - Chapter 3=friend" or t[2] ~= "Stranger - Chapter 2-1=public" then bad[#bad + 1] = "found: " .. table.concat(t, ", ") end
    -- commands go out one at a time
    coop8_net_command("session data mode tps") coop8_net_command("session data mode fps") coop8_net_command("session data mode -")
    TSM = { queued = #coop8_lobby_data.queue }
    if TSM.queued < 2 then bad[#bad + 1] = "queue " .. TSM.queued end
    coop8_session_fake = base("joined")
elseif stage == 2 then
    if #coop8_lobby_data.queue ~= 0 then bad[#bad + 1] = "queue still " .. #coop8_lobby_data.queue end
    if coop8_join_forced and coop8_join_forced() ~= "joiner" then bad[#bad + 1] = "joined -> forced " .. tostring(coop8_join_forced()) end
    coop8_session_fake = base("none")
else
    if coop8_join_forced and coop8_join_forced() ~= nil then bad[#bad + 1] = "after the session: forced " .. tostring(coop8_join_forced()) end
    coop8_session_fake, coop8_sessions_fake, coop8_invites_fake = nil, nil, nil
end
return "TSM " .. stage .. " " .. (#bad == 0 and "PASS" or ("FAIL: " .. table.concat(bad, "; ")))
