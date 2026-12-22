-- t_lobby_page.lua (bot test, the co-op lobby plan Task 4): the main menu's Co-op page in a session is the lobby. The
-- host: Start the game... (the Ready check first), Your character, Invite a friend, Leave session; a guest: Ready (a
-- toggle), Your character, Leave session. coop8_lobby_info() is the header: the session's details and "Players n/m".
local function at_menu()
    local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local go = sc and sc:call("findGameObject(System.String)", "GUIMainMenu")
    return go and go:call("getComponent(System.Type)", sdk.typeof("app.GUIMainMenu"))
end
if not at_menu() then return "SKIP: not at the main menu" end      -- (run_tests.py runs it in play too)
if not (coop8_lobby_root_page and coop8_lobby_session_lines) then return "FAIL lobby missing" end
if not coop8_lobby_info then return "FAIL coop8_lobby_info missing" end
local bad, n = {}, 0
local function want(what, got, w)
    n = n + 1
    if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " (want " .. tostring(w) .. ")" end
end
local function labels(lines)
    local t = {}
    for _, l in ipairs(lines) do
        if not l.note then t[#t + 1] = type(l.label) == "function" and (l.label()) or l.label end
    end
    return table.concat(t, ", ")
end
local function line(lines, name)
    for _, l in ipairs(lines) do if (type(l.label) == "function" and (l.label()) or l.label) == name then return l end end
end
local saved, was_ready = coop8_session_fake, coop8_lobby_ready()
local host_row = { id = "1", name = "Me", host = true, me = true, ready = false, diff = "Hardcore" }
coop8_session_fake = { state = "hosting", type = "invite", lobby = "109775241000000001", owner = "1", owner_name = "Me",
    peer = "2", peer_name = "Friend", members = 2, error = "-", members_list = { host_row, { id = "2", name = "Friend", ready = false } } }
want("host lines", labels(coop8_lobby_session_lines("main")), "Start the game..., Your character, " .. (coop8_rose_owned() and "What to play, " or "") .. "Invite a friend, Leave session")
local root = coop8_lobby_root_page()
root.build()
want("host title", root.title, "Co-op lobby")
local info = coop8_lobby_info()
want("info title", info.title, "Co-op lobby")
want("players", info.lines[#info.lines], "Players 2/2")
want("type and difficulty", (info.lines[1] or ""):find("Invite only", 1, true) ~= nil and (info.lines[1] or ""):find("Hardcore", 1, true) ~= nil, true)
-- Start the game... with the friend not ready: the wait page; ready: the starts
local opened = {}
local real_open = coop8_gamemenu_open
coop8_gamemenu_open = function(menu, page) opened[#opened + 1] = page return true end
local ok, err = pcall(function()
    line(coop8_lobby_session_lines("main"), "Start the game...").run(os.clock())
    want("not ready: wait page", opened[1] and opened[1].title, "Not everyone is ready")
    coop8_session_fake.members_list[2].ready = true
    line(coop8_lobby_session_lines("main"), "Start the game...").run(os.clock())
    want("ready: the starts", opened[2] and opened[2].title, "Start the game")
    local sl = opened[2] and labels(opened[2].build()) or ""
    want("starts page has New Game", sl:find("Start: New Game", 1, true) ~= nil, true)
    line(coop8_lobby_session_lines("main"), "Your character").run(os.clock())
    want("Your character page", opened[3] and opened[3].title, "Your character")
end)
coop8_gamemenu_open = real_open
if not ok then bad[#bad + 1] = "error: " .. tostring(err) end
-- a guest
coop8_session_fake = { state = "joined", type = "invite", lobby = "109775241000000001", owner = "1", owner_name = "Host",
    peer = "1", members = 2, error = "-", members_list = { { id = "1", name = "Host", host = true, me = false, diff = "Casual" },
    { id = "2", name = "Me", host = false, me = true, ready = false } } }
coop8_lobby_set_ready(false)
local gl = coop8_lobby_session_lines("main")
want("guest lines", labels(gl), "Ready, Your character, Leave session")
local r = line(gl, "Ready")
want("ready value", r and (type(r.value) == "function" and r.value() or r.value), "Not ready")
if r then r.run(os.clock()) end
want("toggled ready", coop8_lobby_ready(), true)
r = line(coop8_lobby_session_lines("main"), "Ready")
want("ready value now", r and (type(r.value) == "function" and r.value() or r.value), "Ready")
if r then r.run(os.clock()) end
want("toggled back", coop8_lobby_ready(), false)
want("guest info: host's difficulty", (coop8_lobby_info().lines[1] or ""):find("Casual", 1, true) ~= nil, true)
-- no session: the old lines, title Co-op
coop8_session_fake = { state = "none", type = "-", lobby = "-", owner = "-", owner_name = "-", peer = "-", members = 0, error = "-", members_list = {} }
want("no session first line", labels(coop8_lobby_session_lines("main")):sub(1, 10), "Quick join")
root = coop8_lobby_root_page()
root.build()
want("no session title", root.title, "Co-op")
-- F9 / the pause menu keep their lines
coop8_session_fake = { state = "joined", type = "invite", lobby = "1", owner = "1", owner_name = "Host", peer = "1", members = 2, error = "-", members_list = {} }
want("pause: no Ready line", labels(coop8_lobby_session_lines("pause")):find("Ready", 1, true), nil)
coop8_lobby_set_ready(was_ready)
coop8_session_fake = saved
if #bad > 0 then return "FAIL " .. table.concat(bad, "; ") end
return "TLP PASS " .. n
