-- t_review_lobby.lua (bot test, final review 2026-11-29 fixes in coop8_lobby.lua / coop8_menu.lua). Any copy with
-- CoopNet running. Stages (TRL_STAGE):
-- 1 = the Start lines follow the game's own list (I2); F9's Search sessions sends a search (I1); an inviting friend in
--     Join a friend joins that session (M1); Find shows "Searching..." right after a search, not old results (M2);
--     then a stuck command file (fs.read held) with a command queued;
-- 2 (12 s later) = the queue gave up with a message instead of waiting for ever (M4). Commands queued by this test are
-- taken out before they reach CoopNet. Prints "TRL <stage> PASS" / "TRL <stage> FAIL: ...".
local stage = TRL_STAGE or 1
local L = coop8_lobby_data
if not (L and coop8_lobby_start_lines and coop8_lobby_pages and coop8_menu_open_page) then return "TRL " .. stage .. " FAIL: scripts missing" end
local function labels(lines)
    local t = {}
    for _, l in ipairs(lines or {}) do t[#t + 1] = tostring(type(l.label) == "function" and l.label() or l.label) end
    return t
end
local function queued(prefix) for _, q in ipairs(L.queue) do if q:sub(1, #prefix) == prefix then return true end end return false end
local bad = {}
local NEW, LOAD, CONT = 3589534347, 1897732989, 3262971958
if stage == 1 then
    coop8_session_fake = { state = "hosting", type = "invite", lobby = "109775241000000001", owner = "1", owner_name = "Me",
        peer = "-", peer_name = "-", members = 1, error = "-" }
    coop8_lobby_menu_types_fake = { [NEW] = true }                  -- a host with no save: New Game only
    local t = labels(coop8_lobby_start_lines("main"))
    if #t ~= 1 or t[1] ~= "Start: New Game" then bad[#bad + 1] = "no-save host: " .. table.concat(t, ", ") end
    coop8_lobby_menu_types_fake = { [NEW] = true, [LOAD] = true, [CONT] = true }
    t = labels(coop8_lobby_start_lines("main"))
    if #t ~= 3 then bad[#bad + 1] = "host with saves: " .. table.concat(t, ", ") end
    coop8_lobby_menu_types_fake = nil
    coop8_session_fake = { state = "none", type = "-", lobby = "-", owner = "-", owner_name = "-", peer = "-", peer_name = "-", members = 0, error = "-" }
    -- F9: Session > Search sessions searches
    L.queue = {}
    local M = coop8_menu_state
    M.stack = nil
    coop8_menu_open_page({ title = "Session", build = function() return coop8_lobby_session_lines("pause") end })
    for _, l in ipairs(M.stack[1].build()) do if l.label == "Search sessions" then l.run(os.clock()) end end
    if not queued("session find") then bad[#bad + 1] = "F9 Search sessions sent no search" end
    -- right after a search: "Searching...", not the last results
    local st = coop8_sessions_found().state
    if st ~= "searching" then bad[#bad + 1] = "after a search the list says " .. tostring(st) end
    M.stack = nil
    -- Join a friend: a friend who invites us -> that session
    L.queue = {}
    -- (friends on our CoopNet's version: Join a friend lists only those)
    local ver = (fs.read("coopnet_status.txt") or ""):match("version=(%S+)") or "?"
    coop8_friends_fake = { { id = "11", flags = "RCIL", ver = ver, name = "Inviter" }, { id = "12", flags = "RCL", ver = ver, name = "Hoster" },
        { id = "13", flags = "RC", ver = ver, name = "Player" } }
    coop8_invites_fake = { { lobby = "109775241000000009", id = "11", mode = "tps", chapter = "Chapter 3", name = "Inviter" } }
    local page = coop8_lobby_pages.join_friend("pause", 7)
    local lines = page.build()
    for _, l in ipairs(lines) do if l.label == "Inviter" then l.run(os.clock()) end end
    if not queued("session join 109775241000000009") then bad[#bad + 1] = "an inviting friend didn't join their session (" .. table.concat(L.queue, " | ") .. ")" end
    L.queue = {}
    M.stack = nil
    coop8_friends_fake, coop8_invites_fake, coop8_session_fake = nil, nil, nil
    -- a stuck command file: the queue gives up
    TRL = { read = fs.read }
    fs.read = function(name, ...) if name == "coopnet_command.txt" then return "stuck" end return TRL.read(name, ...) end
    coop8_net_command("session data mode -")
    TRL.t0 = os.clock()
elseif stage == 2 then
    if TRL and TRL.read then fs.read = TRL.read end
    if #L.queue ~= 0 then bad[#bad + 1] = "the queue still holds " .. #L.queue .. " after " .. string.format("%.0f", os.clock() - (TRL and TRL.t0 or 0)) .. " s" end
    if not L.gave_up_t then bad[#bad + 1] = "no message about CoopNet not answering" end
end
return "TRL " .. stage .. " " .. (#bad == 0 and "PASS" or ("FAIL: " .. table.concat(bad, "; ")))
