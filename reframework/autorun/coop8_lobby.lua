-- coop8_lobby.lua: village-coop's co-op sessions in the menus (v0.4). Host one (Public: anyone with the mod finds it;
-- Friends only: your Steam friends find it; Invite only: nobody finds it, you invite friends), Quick join (the first
-- open session found), Search sessions (every one found, friends' first, then public ones: pick one), answer invites,
-- and - for the session's host, in the main menu - start the game for both.
-- The Steam side is CoopNet.cs's (CoopSession): this script writes "session ..." lines to coopnet_command.txt and reads
-- coopnet_session.txt, coopnet_sessions.txt and coopnet_invites.txt. The pages show in the game's main menu
-- (coop8_gamemenu.lua) and in the F9 menu in play (coop8_menu.lua).
--
-- For the other scripts:
--   coop8_net_command(text)          a command for CoopNet; one at a time (the next once CoopNet took the last)
--   coop8_session()                  { state, type, lobby, owner, owner_name, peer, members, error, self, members_list }
--   coop8_lobby_ready() / coop8_lobby_set_ready(bool)   our own Ready (a guest's, in the lobby)
--   coop8_lobby_not_ready()          the host's guests who aren't ready (names); {} when not hosting
--   coop8_sessions_found()           { state, raw, list = { { lobby, kind, host_id, members, mode, chapter, host_name } } }
--   coop8_invites()                  { { lobby, id, mode, chapter, name } }
--   coop8_lobby_session_lines(menu)  the session's lines for a page ("main", "pmenu": the pause menu's list, or "pause": F9)
--   coop8_lobby_root_page()          the main menu's co-op page
-- Bot tests: coop8_session_fake, coop8_sessions_fake, coop8_invites_fake (tables) stand in for the files.

local GEN = (coop8_lobby_gen or 0) + 1
coop8_lobby_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_lobby] " .. tostring(msg)) end end

local TYPE_NAME = { public = "Public", friends = "Friends only", invite = "Invite only", code = "With a code", ["local"] = "Split screen" }
-- split screen (coop8_split.lua): the session is the two games' own - nobody joins, invites or leaves; player 1 adds and removes player 2
local function split() return coop8_split_linked ~= nil and coop8_split_linked() == true end
local MSG_FOR = 10                    -- s a failure / "the host left" stays on the page
local L = coop8_lobby_data or {}
coop8_lobby_data = L
L.queue = L.queue or {}
L.session = L.session or { state = "none", type = "-", lobby = "-", owner = "-", owner_name = "-", peer = "-", members = 0, error = "-",
    members_list = {} }
L.read_t, L.found_t, L.inv_t, L.friends_t, L.status_t = -100, -100, -100, -100, -100

local function say(text)
    log(text)
    if coop8_join_say then pcall(coop8_join_say, text) end
end

-- Commands to CoopNet -------------------------------------------------------------------------------------------
function coop8_net_command(text)
    if coop8_lobby_gen ~= GEN then return false end
    L.queue[#L.queue + 1] = text
    return true
end
local GIVE_UP = 10                     -- s a command may wait for CoopNet to take the one before
local function pump_commands(now)
    if #L.queue == 0 then L.wait_t = nil return end
    if L.pump_t and now - L.pump_t < 0.25 and now >= L.pump_t then return end    -- (a file read: 4 times a second)
    L.pump_t = now
    local cur = fs.read("coopnet_command.txt")
    if cur ~= nil and cur ~= "" then                            -- CoopNet hasn't taken the last one yet
        L.wait_t = L.wait_t or now
        if now - L.wait_t > GIVE_UP or now < L.wait_t then
            log("CoopNet took no command for " .. GIVE_UP .. " s: " .. #L.queue .. " dropped")
            L.queue, L.wait_t, L.gave_up_t = {}, nil, now
            say("The co-op connection isn't answering (is the co-op plugin running?)")
        end
        return
    end
    L.wait_t = nil
    local text = table.remove(L.queue, 1)
    local ok = pcall(fs.write, "coopnet_command.txt", text)
    log("command: " .. text .. " ok=" .. tostring(ok))
end

-- What CoopNet says ---------------------------------------------------------------------------------------------
local function fresh(key, every)
    local now = os.clock()
    if now - L[key] >= every or now < L[key] then L[key] = now return true end
    return false
end
local function kv(text)
    local t = {}
    for line in (text or ""):gmatch("[^\r\n]+") do
        local k, v = line:match("^(%w+)=(.*)$")
        if k then t[k] = v end
    end
    return t
end
local function tabs(line)
    local out = {}
    for f in (line .. "\t"):gmatch("([^\t]*)\t") do out[#out + 1] = f end
    return out
end
-- The lobby's members (2026-12-21, the co-op lobby): CoopNet's "member<i>=" lines, "<id>\t<name>\t<host 0|1>\t<look>\t
-- <view>\t<ready>\t<diff>", in the lobby's order; "self=" is our own id. "-" reads as nil.
function coop8_lobby_members_parse(t)
    local out = {}
    for i = 1, 8 do
        local line = t["member" .. i]
        if not line then break end
        local f = tabs(line)
        if #f >= 7 then
            local function v(x) if x == nil or x == "" or x == "-" then return nil end return x end
            out[#out + 1] = { id = f[1], name = v(f[2]), host = f[3] == "1", look = v(f[4]), view = v(f[5]), ready = f[6] == "1",
                diff = v(f[7]), pads = v(f[8]), scr = v(f[9]), me = t.self ~= nil and f[1] == t.self }
        end
    end
    return out
end
-- A session file that couldn't be read (another program has it open, half of it there) isn't "no session": what was known
-- stays, for up to 5 s (review 2026-12-21: one failed read left the lobby, and joined it anew). "new" / "keep". Pure.
function coop8_lobby_session_text(last, text, missed)
    if ("\n" .. (text or "")):find("\nstate=%w") then return "new" end
    return last ~= nil and (missed or 0) < 10 and "keep" or "new"
end
-- The host's pick of what to play belongs to its session; adding or removing the player beside us changes the session (Steam's, or the two games'
-- own), not the pick. last: the session we hosted last, -> the new one
function coop8_lobby_carry(game, last, s)
    if s.state ~= "hosting" then return last end
    if game and last and game.lobby == last.lobby and s.lobby ~= last.lobby and (s.type == "local") ~= (last.type == "local") then game.lobby = s.lobby end
    return { lobby = s.lobby, type = s.type }
end
function coop8_session()
    if type(coop8_session_fake) == "table" then return coop8_session_fake end
    -- (a file read: twice a second in the menus and with F9 open, every 2 s while playing)
    local playing = coop8_in_play and coop8_in_play() and not (coop8_menu_state and coop8_menu_state.open)
    if fresh("read_t", playing and 2.0 or 0.5) then
        local text = safe(fs.read, "coopnet_session.txt")
        if L.session_read and coop8_lobby_session_text(L.session, text, L.session_missed) == "keep" then
            L.session_missed = (L.session_missed or 0) + 1
            return L.session
        end
        L.session_read, L.session_missed = true, 0
        local t = kv(text)
        L.session = { state = t.state or "none", type = t.type or "-", code = t.code or "-", lobby = t.lobby or "-", owner = t.owner or "-",
            owner_name = t.ownerName or "-", peer = t.peer or "-", peer_name = t.peerName or "-",
            members = tonumber(t.members) or 0, max = tonumber(t.max) or 2, error = t.error or "-", self = t.self or "-", chapter = t.chapter or "-", game = t.game or "-", place = t.place or "-",
            members_list = coop8_lobby_members_parse(t) }
        L.hosted = coop8_lobby_carry(L.game, L.hosted, L.session)
    end
    return L.session
end
function coop8_sessions_found()
    if type(coop8_sessions_fake) == "table" then return coop8_sessions_fake end
    if fresh("found_t", 0.5) then
        local text = fs.read("coopnet_sessions.txt") or ""
        local found = { state = "none", raw = 0, list = {} }
        local stale = false
        for line in text:gmatch("[^\r\n]+") do
            local st, ts, raw = line:match("^find=(%S+) (%d+) raw=(%d+)")
            if st then
                found.state, found.raw = st, tonumber(raw) or 0
                -- an answer to an older search: the new one is still on its way (final review 2026-11-29: the last
                -- results showed, and could be joined, for a second after "Search again")
                if L.find_sent and (tonumber(ts) or 0) < L.find_sent then stale = true end
            else
                local f = tabs(line)
                if #f >= 7 then
                    found.list[#found.list + 1] = { lobby = f[1], kind = f[2], host_id = f[3], members = f[4], mode = f[5],
                        chapter = f[6], host_name = f[7] }
                end
            end
        end
        if stale then found = { state = "searching", raw = 0, list = {} } end
        L.found = found
    end
    return L.found or { state = "none", raw = 0, list = {} }
end
function coop8_invites()
    if type(coop8_invites_fake) == "table" then return coop8_invites_fake end
    if fresh("inv_t", 0.5) then
        local list = {}
        for line in (fs.read("coopnet_invites.txt") or ""):gmatch("[^\r\n]+") do
            local f = tabs(line)
            if #f >= 5 then list[#list + 1] = { lobby = f[1], id = f[2], mode = f[3], chapter = f[4], name = f[5] } end
        end
        L.invites = list
    end
    return L.invites or {}
end
-- CoopNet's version (the sessions' "ver"): friends running another version can't be in our sessions
local function net_version()
    if fresh("status_t", 2.0) then L.version = kv(fs.read("coopnet_status.txt")).version end
    return L.version
end
coop8_lobby_net_version = net_version          -- (for the bot tests)
-- online Steam friends: { id, name, flags, ver }
local function friends()
    if type(coop8_friends_fake) == "table" then return coop8_friends_fake end
    if fresh("friends_t", 1.0) then
        local list = {}
        for line in (fs.read("coopnet_friends.txt") or ""):gmatch("[^\r\n]+") do
            local id, flags, ver, name = line:match("^(%d+)\t(%S+)\t(%S+)\t(.*)$")
            if id then list[#list + 1] = { id = id, flags = flags, ver = ver, name = name ~= "" and name or id } end
        end
        table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
        L.friends = list
    end
    return L.friends or {}
end
local function name_of(id)
    if split() then      -- (there are two: us and the other one)
        local me = coop8_split_player and coop8_split_player() or 1
        return "Player " .. (id == coop8_session().self and me or 3 - me)
    end
    for _, f in ipairs(friends()) do if f.id == id then return f.name end end
    return nil
end

function coop8_lobby_friend_name(id) return name_of(id) end

-- The session decides who hosts (coop8_join.lua) -----------------------------------------------------------------
local function apply_roles()
    local s = coop8_session()
    if s.state == "hosting" then
        if coop8_join_force then coop8_join_force("host") end
        L.forced = true
    elseif s.state == "joined" then
        if coop8_join_force then coop8_join_force("joiner") end
        L.forced = true
    elseif L.forced then
        L.forced = false
        if coop8_join_force then coop8_join_force(nil) end
        log("session over (" .. s.state .. "): the roles are free again")
    end
end
-- The host keeps its session's chapter and first / third person up to date (what others see in Search sessions).
local function chapter_text()
    local ch = coop8_current_chapter and coop8_current_chapter()
    return coop8_chapter_label(ch)
end
-- First or third person: in play the game's mode; at the menu the player's last choice (GameRecordManager.isTPSMode,
-- what the game's View Mode screen starts on; UtilApp.isTPSGameMode says false there, bot B 2026-11-29).
local function tps_choice()
    if coop8_in_play and coop8_in_play() then
        local m = sdk.find_type_definition("app.UtilApp"):get_method("isTPSGameMode")
        local ok, v = pcall(m.call, m, nil)
        if ok and v ~= nil then return v == true end
    end
    local grm = sdk.get_managed_singleton("app.GameRecordManager")
    local v = grm and safe(grm.call, grm, "isTPSMode")
    if v == nil then return nil end
    return v == true
end
local function mode_text()
    local v = tps_choice()
    if v == nil then return "-" end
    return v and "tps" or "fps"
end

-- What the session plays (2026-12-22, a lobby per game mode): its host's choice, the story until they say otherwise, told
-- to everybody as the session's "game": "story", "rose", "merc <stage>" ("merc": their stages aren't known yet). It goes with the session. A word this version
-- doesn't know is the story.
function coop8_lobby_game_parse(text)
    local kind, arg = tostring(text or ""):match("^(%a+) ?(%d*)$")
    if kind == "rose" then return { kind = "rose" } end
    if kind == "merc" then return { kind = "merc", stage = coop8_mercs_stage_name(arg) and math.tointeger(tonumber(arg)) or nil } end
    return { kind = "story" }
end
function coop8_lobby_game_text(g) return g.kind == "merc" and g.stage and "merc " .. g.stage or g.kind end
local function owned() return coop8_rose_owned ~= nil and coop8_rose_owned() == true end
function coop8_lobby_game()
    local s = coop8_session()
    if s.state == "joined" then return coop8_lobby_game_parse(s.game) end
    local g = L.game
    if s.state ~= "hosting" or not g or g.lobby ~= s.lobby or not owned() then return { kind = "story" } end
    if g.kind == "merc" then return { kind = "merc", stage = coop8_mercs_known() and coop8_mercs_open_stage(g.stage) or nil } end
    return { kind = g.kind }
end
-- the host picks it, at the main menu -> done?
function coop8_lobby_set_game(kind, stage)
    local s = coop8_session()
    if s.state ~= "hosting" or not owned() or coop8_in_play and coop8_in_play() then return false end
    L.game = { kind = kind, stage = stage, lobby = s.lobby }
    L.data_t, L.started = nil, nil                  -- (told at once)
    if coop8_mercs_drop_start then coop8_mercs_drop_start("another pick in the lobby") end
    log("the session plays " .. coop8_lobby_game_text(coop8_lobby_game()))
    return true
end
-- What a start of ours starts: the host can pick anything on the game's own menus too, and the lobby is then what they really
-- play (review 2026-12-22). It counts once they are in the game: until then a guest's Ready is for the lobby as it was.
function coop8_lobby_started_game(kind, field)
    if kind == "merc" then return { kind = "merc", stage = coop8_mercs_params(field).stage } end
    return { kind = kind == "rose" and "rose" or "story" }
end
-- twice a second. A guest's Ready is for what the lobby plays: another mode takes it back (another stage doesn't). A session word
-- that isn't in (a moment after joining, an older host's) says nothing.
function coop8_lobby_game_watch(playing)
    local s = coop8_session()
    if s.state == "hosting" and L.started and playing then
        L.game, L.started, L.data_t = { kind = L.started.kind, stage = L.started.stage, lobby = s.lobby }, nil, nil
    end
    if s.state ~= "joined" then L.game_kind = nil return end
    if s.game == nil or s.game == "-" then return end
    local kind = coop8_lobby_game().kind
    if L.game_kind and L.game_kind ~= kind and L.ready and not playing then
        log("the host plays another mode: not ready for it yet")
        coop8_lobby_set_ready(false)
        say("The session plays " .. (kind == "rose" and "Shadows of Rose" or kind == "merc" and "The Mercenaries" or "the story") .. " now: pick Ready again")
    end
    L.game_kind = kind
end
-- who we are in the lobby: Rose in her story, the mode's own character in The Mercenaries, else the look we picked
function coop8_lobby_look()
    local g = coop8_lobby_game()
    if g.kind == "rose" then return "rose" end
    if g.kind == "merc" then return coop8_mercs_char_look() end
    return coop8_my_look or "ethan"
end

-- The lobby's picture (2026-12-26): where the host plays, or played last, as the game's own loading screen shows it (its save points
-- name one of some thirty pictures: SaveDetailData.Unit.AsyncName, "Loading017"). "<picture> <chapter>": "017 Chapter2_6", "r005 Chapter10_2_3".
function coop8_lobby_place_word(async, chapter)
    local r, d = tostring(async or ""):match("^(C?h?1?0?)Loading(%d%d%d)$")
    if not d or (r ~= "" and r ~= "Ch10") or not chapter then return nil end
    local w = (r == "Ch10" and "r" or "") .. d .. " " .. chapter
    return coop8_lobby_place_take(w) and w or nil
end
function coop8_lobby_place_take(text)
    local pic, chapter = tostring(text or ""):match("^(r?%d%d%d) (Chapter[%d_]+)$")
    if not pic or not coop8_lobbyui_pic_path or not coop8_lobbyui_pic_path(pic) then return nil end
    return pic, chapter
end
local PLACE_FILE = "coop8_place.json"          -- { story =, rose = }: the last of each
local function places()
    if not L.places then
        local raw = safe(fs.read, PLACE_FILE)
        local t = raw and raw:find("{") and safe(json.load_file, PLACE_FILE)
        L.places = type(t) == "table" and t or {}
    end
    return L.places
end
function coop8_lobby_place_own(kind) return (kind == "story" or kind == "rose") and places()[kind] or nil end
local place_t = -100
local function place_step(now)                 -- (while playing: the save point the game is at)
    if now - place_t < 3 and now >= place_t then return end
    place_t = now
    if not (coop8_in_play and coop8_in_play()) then return end
    local slm = sdk.get_managed_singleton("app.SaveLoadManager")
    local at = slm and slm:get_field("SaveCurrentDetail")
    -- (the chapter only when the save point changes: it costs a search of the scene, and between the two the old picture would go
    -- under the new chapter's name; review 2026-12-26)
    if not at or at == 0 or at == L.place_at then return end
    local ch = coop8_current_chapter and coop8_current_chapter()
    if not ch then return end
    L.place_at = at
    for _, d in ipairs(coop8_elements(slm:get_field("SaveDetailDataList"):call("ToArray"))) do
        for _, u in ipairs(coop8_elements(d:get_field("Units"):call("ToArray"))) do
            if sdk.find_type_definition("app.DefineID"):get_field("Hash"):get_data(u:get_field("SaveID")) == at then
                local w, kind = coop8_lobby_place_word(u:get_field("AsyncName"), ch), coop8_rose_chapter(ch) and "rose" or "story"
                if w and places()[kind] ~= w then places()[kind] = w pcall(json.dump_file, PLACE_FILE, L.places) log("place: " .. w) end
                return
            end
        end
    end
end
local function host_data()
    local s = coop8_session()
    if s.state ~= "hosting" or s.lobby ~= L.sent_lobby then L.sent_chapter, L.sent_mode, L.sent_game, L.sent_place, L.sent_lobby = nil, nil, nil, nil, s.lobby end
    if s.state ~= "hosting" then return end
    local game = coop8_lobby_game_text(coop8_lobby_game())
    if game ~= L.sent_game then L.sent_game = game coop8_net_command("session data game " .. game) end
    local ch, md = chapter_text(), mode_text()
    local pl = coop8_lobby_place_own(coop8_lobby_game().kind) or "-"
    if pl ~= L.sent_place then L.sent_place = pl coop8_net_command("session data place " .. pl) end
    if ch ~= L.sent_chapter then L.sent_chapter = ch coop8_net_command("session data chapter " .. ch) end
    if md ~= L.sent_mode then L.sent_mode = md coop8_net_command("session data mode " .. md) end
end

-- Pages ---------------------------------------------------------------------------------------------------------
-- The same pages in the main menu (coop8_gamemenu.lua) and in the F9 menu (coop8_menu.lua).
-- menu: "main" (the main menu's list, coop8_gamemenu.lua), "pmenu" (the pause menu's list, coop8_pausemenu.lua), else
-- the drawn F9 menu (coop8_menu.lua)
local function open(menu, page)
    if menu == "main" then return coop8_gamemenu_open and coop8_gamemenu_open("main", page) end
    if menu == "pmenu" then return coop8_pausemenu_open and coop8_pausemenu_open(page) end
    return coop8_menu_open_page and coop8_menu_open_page(page)
end
local function back(menu)
    if menu == "main" then return coop8_gamemenu_back and coop8_gamemenu_back("main") end
    if menu == "pmenu" then return coop8_pausemenu_back and coop8_pausemenu_back() end
    return coop8_menu_back_page and coop8_menu_back_page()
end
local function back_line(menu) return { label = "Back", hint = "", run = function() back(menu) end } end
-- (note: a line that does nothing; the main menu puts the cursor there when the line it was on went away)
local function note(text, hint) return { label = text, hint = hint or "", note = true, run = function() end } end
-- the page on top of that menu now (pages are tables: the same one while it shows)
local function showing(menu, page)
    if menu == "main" then return coop8_gamemenu_top ~= nil and coop8_gamemenu_top("main") == page end
    if menu == "pmenu" then return coop8_pausemenu_top ~= nil and coop8_pausemenu_top() == page end
    local M = coop8_menu_state
    return M ~= nil and M.open == true and M.stack ~= nil and M.stack[#M.stack] == page
end

local function host(menu, kind)
    L.last = "host"
    coop8_net_command("session host " .. kind)
    say("Opening the session (" .. TYPE_NAME[kind] .. ")...")
    back(menu)
end
-- chapter: the host's chapter as the session list showed it ("-": the host is at the menu). Joining a host who is
-- playing starts our game at once (owner 2026-11-30: "when someone joins a session in the co op menu the session is
-- currently progressing they should join in automatically not have to press continue"; see join_started below).
function coop8_lobby_note_join(lobby, chapter)          -- (also for the tests: a join asked, with no Steam call)
    if coop8_lobby_gen ~= GEN then return end
    L.join_ask = { lobby = lobby, chapter = chapter or "-", t = os.clock() }
end
local function join(menu, lobby, who, chapter)
    L.last = "join"
    coop8_lobby_note_join(lobby, chapter)
    coop8_net_command("session join " .. lobby)
    say("Joining " .. (who or "the session") .. "...")
end
-- out of the code page and the search it was opened from, so that the lobby opens. (Coming back to the search looks again and
-- calls the last thing done a search: not then)
local function leave_code(menu)
    L.leaving = true
    pcall(back, menu)
    if L.find_page and showing(menu, L.find_page) then pcall(back, menu) end
    L.leaving = nil
end
function coop8_lobby_last() return L.last end
local function start_find(code)
    L.last = "find"
    L.find_sent = os.time()
    L.found, L.found_t = { state = "searching", raw = 0, list = {} }, os.clock()
    coop8_net_command(code and "session find " .. code or "session find")
end
local function invite_from(id)
    for _, v in ipairs(coop8_invites()) do if v.id == id then return v end end
    return nil
end
-- Split screen: a second player on this PC (coop8_split.lua, split-screen.ps1) ---------------------------------------------------
-- can player 2 be added now? -> true, or false and why, or nil: there is no such line (a guest, player 2's own game, no helper)
function coop8_split_can_add(s)
    if split() or not (coop8_split_ready and coop8_split_ready()) or s.state == "joined" or s.state == "joining" then return nil end
    if #(s.members_list or {}) > 1 or (tonumber(s.members) or 0) > 1 then return false, "Not while friends online are in the session." end
    return true
end
local INPUT = { keyboard = "Keyboard and mouse", pad = "Controller" }
local SCREEN = { stacked = "Top and bottom", side = "Side by side", monitors = "One monitor each" }
local ROOM_FOR_TWO = 12                -- GB of free memory
function coop8_split_page(menu, deep)          -- deep: the pages under it that go too once player 2 is added
    return { title = "Split screen", build = function()
        coop8_split_look()
        local c, h = coop8_menu_split(), coop8_split_helper() or { monitors = 1, room = 99 }
        if c.screen == "monitors" and h.monitors < 2 then c.screen = "stacked" end
        local function row(label, k, value, hint)
            return { label = label, value = value, hint = hint, run = function() coop8_menu_split(coop8_split_choose(coop8_menu_split(), k, h.monitors)) end }
        end
        return {
            row("Player 1", "one", INPUT[c.one], "That's you. Only one of you can use the keyboard and mouse."),
            row("Player 2", "two", INPUT[c.two], "The player beside you. Only one of you can use the keyboard and mouse."),
            row("Screen", "screen", SCREEN[c.screen], "On the monitor this game is on" .. (h.monitors > 1 and ", or one monitor each." or ".")),
            row("Frame rate", "fps", tostring(math.floor(c.fps)), "The most each game shows in a second. Lower is easier for the PC."),
            row("Graphics", "light", c.light and "Lighter for both" or "As now", "Two games at once need more memory. Lighter: low textures and shadows while split."),
            { label = "Add player 2", hint = h.room < ROOM_FOR_TWO and ("This PC has only %d GB of memory free: two games may stutter or not start. Close other programs first."):format(math.floor(h.room))
                or "A second game starts for them behind yours. The first time takes some minutes.",
                run = function()
                    local ok, why = coop8_split_can_add(coop8_session())
                    if not ok then say(why or "Not now") return end
                    coop8_split_add({ inputs = { c.one, c.two }, screen = c.screen, fps = c.fps, light = c.light })
                    for _ = 1, 1 + (deep or 0) do back(menu) end
                end },
            back_line(menu),
        }
    end }
end
local function add_line(menu, deep)
    local ok, why = coop8_split_can_add(coop8_session())
    if ok == nil then return nil end
    return { label = "Add a player on this PC", hint = why or "Split screen: for the player beside you.",
        run = function() if ok then open(menu, coop8_split_page(menu, deep)) else say(why) end end }
end
function coop8_split_remove_page(menu)
    return { title = "Remove player 2", build = function()
        return { { label = "Yes, remove player 2", hint = "Closes their game: what they last saved stays. You get the whole screen back.",
            run = function() coop8_split_remove() say("Player 2 is out") back(menu) end }, back_line(menu) }
    end }
end
function coop8_split_word()             -- what player 2's game is doing
    local _, msg = nil, nil
    if coop8_split_phase then _, msg = coop8_split_phase() end
    return msg or "Their game is starting."
end
-- (why they are gone, before the line's own hint)
function coop8_split_lost_why()
    local _, msg = coop8_split_phase()
    return msg and msg ~= "" and msg .. (msg:find("%p$") and " " or ". ") or nil
end
-- player 1's lines while split screen is on
local function split_lines(menu, lines)
    if not split() or not (coop8_split_ready and coop8_split_ready()) then return end
    if coop8_split_phase() == "lost" then
        lines[#lines + 1] = { label = "Bring player 2 back", hint = (coop8_split_lost_why() or "") .. "Starts their game again. They go on from what they last saved.", run = function() coop8_split_again() end }
    end
    if menu == "main" and coop8_split_can_pick and coop8_split_can_pick() then
        lines[#lines + 1] = { label = "Player 2's character", hint = "Their lobby on the whole screen, for player 2, until they pick Ready. Back brings yours back.", run = function() coop8_split_pick() end }
    end
    lines[#lines + 1] = { label = "Remove player 2", hint = "Closes their game. You play on with the whole screen.", run = function() open(menu, coop8_split_remove_page(menu)) end }
end

local function host_page(menu)
    return { title = "Host a session", build = function()
        local add = menu == "main" and coop8_split_can_add(coop8_session()) and
            { label = "Split screen", hint = "The two of you on this PC, each with half the screen while you play.", run = function() open(menu, coop8_split_page(menu, 1)) end } or nil
        local lines = {
            { label = "Public", hint = "Anyone with the mod can find your session and join.", run = function() host(menu, "public") end },
            { label = "Friends only", hint = "Your Steam friends can find your session and join.", run = function() host(menu, "friends") end },
            { label = "Invite only", hint = "Nobody can find it: you invite friends from the co-op page.", run = function() host(menu, "invite") end },
            { label = "With a code", hint = "You get four digits: whoever you give them to can join (Search sessions, Join with a code).", run = function() host(menu, "code") end },
        }
        lines[#lines + 1] = add
        lines[#lines + 1] = back_line(menu)
        return lines
    end }
end
function coop8_lobby_is_full(members)          -- "2/2", "3/4": pure
    local n, max = tostring(members):match("^(%d+)/(%d+)$")
    return n ~= nil and tonumber(n) >= tonumber(max)
end
local function is_full(f) return coop8_lobby_is_full(f.members) end
local function view_text(f) return f.mode == "tps" and " (third person)" or f.mode == "fps" and " (first person)" or "" end
-- Rows that may be more than a page holds: lines gets the ones that fit in room, and "More..." for the next ones when they
-- don't (2026-12-22: the seventh friend couldn't be invited or joined). key: which list (each remembers its place).
L.page_from = L.page_from or {}
local function add_paged(menu, lines, rows, key, room)
    local n = #rows
    local paged = n > room
    if paged then room = math.max(1, room - 1) end        -- (More...)
    local from = L.page_from[key] or 1
    if not paged or from > n then from = 1 end            -- (fewer now: from the first again)
    local last = math.min(n, from + room - 1)
    for i = from, last do lines[#lines + 1] = rows[i] end
    if not paged then return end
    lines[#lines + 1] = { label = "More...", value = from .. "-" .. last .. " of " .. n, hint = "The next ones.",
        run = function()
            L.page_from[key] = last < n and last + 1 or 1
            if menu == "main" and coop8_gamemenu_refresh then coop8_gamemenu_refresh("main") end   -- (at once)
            if menu == "pmenu" and coop8_pausemenu_refresh then coop8_pausemenu_refresh() end
        end }
end
-- Join with a code (2026-12-26): the four digits the host reads in their lobby, typed, or stepped through line by line (a pad). L.code: the
-- digits so far; L.code_said: what the last search said; L.code_ask: one under way.
local DIGIT = { "First", "Second", "Third", "Fourth" }
local function code_text(gap) local o = {} for i = 1, 4 do o[i] = L.code[i] and tostring(L.code[i]) or "_" end return table.concat(o, gap) end
function coop8_lobby_code_digit(d)          -- (typed; also for the tests)
    if L.code_ask then return end
    if #L.code >= 4 then L.code = {} end
    if #L.code == 0 and d == 0 then return end        -- (none starts with 0)
    L.code[#L.code + 1], L.code_said = d, nil
end
-- "wait" / "failed" / "none" / "full" / "join", the session / "pick" (two hosts with the same digits: by name)
function coop8_lobby_code_found()
    local found = coop8_sessions_found()
    if found.state == "searching" or found.state == "none" then return "wait" end
    if found.state ~= "done" then return "failed" end
    local list = {}
    for _, f in ipairs(found.list) do if f.kind == "code" then list[#list + 1] = f end end
    if #list == 0 then return "none" end
    if #list > 1 then return "pick", list end
    return is_full(list[1]) and "full" or "join", list[1]
end
local function code_page(menu)
    local page
    page = { title = "Join with a code",
        on_show = function() L.code, L.code_said, L.code_ask, L.code_pick, L.code_shown = {}, nil, nil, nil, { menu = menu, page = page } end,
        build = function()
            if L.code_pick and L.code_pick.page == page then
                local lines = {}
                for i = 1, math.min(5, #L.code_pick.list) do
                    local f = L.code_pick.list[i]
                    lines[i] = { label = f.host_name, value = is_full(f) and "full" or f.members, hint = "Two sessions have this code: pick your friend's.",
                        run = function() if not is_full(f) then L.code_pick = nil join(menu, f.lobby, f.host_name, f.chapter) leave_code(menu) end end }
                end
                lines[#lines + 1] = back_line(menu)
                return lines
            end
            local lines = { { label = L.code_said or "Join", value = function() return code_text(" ") end,
                hint = "Type the four digits your host reads in their lobby, or step through them below.",
                run = function()
                    if L.code_ask or #L.code < 4 then return end
                    start_find(code_text(""))
                    L.code_said, L.code_ask = "Looking...", { menu = menu, page = page, t = os.clock() }
                end } }
            for i = 1, 4 do
                lines[#lines + 1] = { label = DIGIT[i] .. " digit", value = function() return L.code[i] and tostring(L.code[i]) or "_" end,
                    hint = "Each press: the next digit.",
                    run = function()
                        if L.code_ask or i > #L.code + 1 then return end          -- (in order)
                        local d = L.code[i]
                        L.code[i], L.code_said = d == nil and (i == 1 and 1 or 0) or d == 9 and (i == 1 and 1 or 0) or d + 1, nil
                    end }
            end
            lines[#lines + 1] = back_line(menu)
            return lines
        end }
    return page
end
local digit_was = {}
local SAID = { failed = "Steam didn't answer", none = "No session has it", full = "That session is full" }
local function code_step()
    local Q = L.code_ask
    if Q then
        if not showing(Q.menu, Q.page) then L.code_ask = nil return end        -- (the page was left: nothing joined)
        local what, f = coop8_lobby_code_found()
        if what == "wait" then
            if os.clock() - Q.t > 30 or os.clock() < Q.t then L.code_ask, L.code_said = nil, SAID.failed end
            return
        end
        L.code_ask, L.code_said = nil, SAID[what]
        if what == "pick" then L.code_pick = { page = Q.page, list = f }
        elseif what == "join" then join(Q.menu, f.lobby, f.host_name, f.chapter) leave_code(Q.menu) end
        if Q.menu == "main" and coop8_gamemenu_refresh then coop8_gamemenu_refresh("main") end
        if Q.menu == "pmenu" and coop8_pausemenu_refresh then coop8_pausemenu_refresh() end
        return
    end
    local P = L.code_shown
    if not P or not showing(P.menu, P.page) then return end
    for d = 0, 9 do
        local now = (coop8_split_keys == nil or coop8_split_keys()) and (safe(reframework.is_key_down, reframework, 0x30 + d) == true or safe(reframework.is_key_down, reframework, 0x60 + d) == true)
        if now and not digit_was[d] then coop8_lobby_code_digit(d) end
        digit_was[d] = now
    end
end
coop8_lobby_code_step = code_step             -- (for the tests)
-- Search sessions: every session found (friends' first, then public ones), as many as the page holds, "More..." for
-- the next ones; pick one to join it.
local function find_page(menu, max)
    local page
    page = { title = "Search sessions",
        on_show = function() L.find_page = page if not L.leaving then start_find() L.page_from.find = 1 end end,
        build = function()
            local found = coop8_sessions_found()
            local lines = {}
            if found.state == "searching" or found.state == "none" then
                lines[#lines + 1] = note("Searching...", "Friends' sessions and public ones.")
            elseif found.state == "failed" then
                lines[#lines + 1] = note("Couldn't search", "Steam didn't answer. Is it online?")
            elseif #found.list == 0 then
                lines[#lines + 1] = note("No sessions found", "Host one, or ask a friend to.")
            end
            -- friends' sessions are listed while the search still runs: the note counts too (review 2026-11-29: five
            -- of them pushed Back off the main menu's seven rows)
            local rows = {}
            for i, f in ipairs(found.list) do
                local full = is_full(f)
                rows[i] = { label = f.host_name .. " - " .. f.chapter,
                    value = f.kind == "friend" and "friend" or (full and "full" or "public"),
                    hint = full and "This session is full." or ("Joins " .. f.host_name .. "'s session" .. view_text(f) .. "."),
                    run = function()
                        if full then return end
                        join(menu, f.lobby, f.host_name, f.chapter)
                        back(menu)
                    end }
            end
            add_paged(menu, lines, rows, "find", max - 3 - #lines)       -- (the code, Search again, Back, the note)
            lines[#lines + 1] = { label = "Join with a code", hint = "Your host has a session with a code: four digits.",
                run = function() open(menu, code_page(menu)) end }
            lines[#lines + 1] = { label = "Search again", hint = "", run = function() start_find() L.page_from.find = 1 end }
            lines[#lines + 1] = back_line(menu)
            return lines
        end }
    return page
end
-- Quick join: a search, then the first open session it finds (the list's order: friends' first, then public ones),
-- only while its page still shows (Back or Cancel first: nothing joined).
local function quick_page(menu, max)
    local page
    page = { title = "Quick join",
        on_show = function() start_find() L.quick = { menu = menu, page = page, t = os.clock() } end,
        build = function()
            local found = coop8_sessions_found()
            if L.quick and L.quick.page == page then
                return { note("Looking for a session...", "Friends' sessions first, then public ones."),
                    { label = "Cancel", hint = "", run = function() L.quick = nil back(menu) end } }
            end
            local lines = {}
            lines[#lines + 1] = found.state == "done" and note("No open sessions right now", "Host one: whoever joins later drops in.")
                or note("Couldn't search", "Steam didn't answer. Is it online?")       -- (failed, or no answer in time)
            lines[#lines + 1] = { label = "Host a session", hint = "You're the host and start the game.",
                run = function() back(menu) open(menu, host_page(menu)) end }
            lines[#lines + 1] = { label = "Search again", hint = "Looks for an open session again.",
                run = function() start_find() L.quick = { menu = menu, page = page, t = os.clock() } end }
            lines[#lines + 1] = back_line(menu)
            return lines
        end }
    return page
end
local QUICK_GIVE_UP = 30               -- s without an answer from the search
local function quick_step()
    local Q = L.quick
    if not Q then return end
    if not showing(Q.menu, Q.page) then L.quick = nil return end     -- the page was left: no join
    local found = coop8_sessions_found()
    if found.state == "searching" or found.state == "none" then
        if os.clock() - Q.t > QUICK_GIVE_UP or os.clock() < Q.t then L.quick = nil end
        return
    end
    L.quick = nil                                                    -- the page now shows what was found
    if found.state ~= "done" then return end
    -- only from outside a session (review 2026-11-29: a double click on a found session joined it, and the second
    -- click started Quick join, whose join would have left the session just picked)
    local st = coop8_session().state
    if st ~= "none" and st ~= "failed" then log("quick join: already in a session (" .. st .. "), nothing joined") return end
    for _, f in ipairs(found.list) do
        if not is_full(f) then
            log("quick join: " .. f.kind .. " session")
            join(Q.menu, f.lobby, f.host_name, f.chapter)
            back(Q.menu)
            return
        end
    end
end
local function invites_page(menu, max)
    return { title = "Invites", build = function()
        local lines, rows = {}, {}
        for _, v in ipairs(coop8_invites()) do
            rows[#rows + 1] = { label = v.name .. " - " .. v.chapter, hint = "Joins " .. v.name .. "'s session.",
                run = function() join(menu, v.lobby, v.name, v.chapter) back(menu) end }
        end
        add_paged(menu, lines, rows, "invites", max - 1)
        if #lines == 0 then lines[1] = note("No invites", "A friend who hosts a session can invite you.") end
        lines[#lines + 1] = back_line(menu)
        return lines
    end }
end
-- (a party of 3-4: everybody in it, not the first friend alone)
function coop8_lobby_is_member(s, id)
    for _, m in ipairs(s.members_list or {}) do if m.id == id then return true end end
    return false
end
local function invite_friend_page(menu, max)
    return { title = "Invite a friend", build = function()
        local lines, rows, ver, s = {}, {}, net_version(), coop8_session()
        for _, f in ipairs(friends()) do
            if f.flags:find("C") and f.ver == ver and f.id ~= s.peer and not coop8_lobby_is_member(s, f.id) then
                rows[#rows + 1] = { label = f.name, hint = "Sends " .. f.name .. " an invite (in Steam and on their co-op page).",
                    run = function() coop8_net_command("session invite " .. f.id) say("Invited " .. f.name) back(menu) end }
            end
        end
        -- (The Mercenaries' lobby has no room for this line)
        local add = menu == "main" and coop8_lobby_game().kind == "merc" and coop8_mercs_known() and add_line(menu, 1) or nil
        add_paged(menu, lines, rows, "invite", max - 1 - (add and 1 or 0))
        if #lines == 0 then lines[1] = note("No friends with the mod online", "They need this version of the mod and the game running.") end
        if add then table.insert(lines, 1, add) end
        lines[#lines + 1] = back_line(menu)
        return lines
    end }
end
-- Join a friend (the way before sessions: straight to a friend playing with the mod). A friend hosting a session is
-- found through Search sessions, which joins the session itself.
local function join_friend_page(menu, max)
    return { title = "Join a friend", build = function()
        local lines, rows = {}, {}
        for _, f in ipairs(friends()) do
            if f.flags:find("C") or f.flags:find("I") then
                local hosting = f.flags:find("L") ~= nil
                local inv = hosting and invite_from(f.id) or nil
                rows[#rows + 1] = { label = f.name,
                    value = inv and "invites you" or (hosting and "session" or (f.flags:find("I") and "invites you" or "playing")),
                    hint = inv and ("Joins " .. f.name .. "'s session: they invited you.")
                        or (hosting and ("In a session: shows it in Search sessions.") or ("Joins " .. f.name .. ". You go to their chapter and side.")),
                    run = function()
                        if inv then join(menu, inv.lobby, f.name, inv.chapter) back(menu) return end
                        if hosting then back(menu) open(menu, find_page(menu, max)) return end
                        coop8_net_command("steam " .. f.id)
                        say("Joining " .. f.name .. "...")
                        back(menu)
                    end }
            end
        end
        add_paged(menu, lines, rows, "join", max - 1)
        if #lines == 0 then lines[1] = note("No friends with the mod online", "Your friend needs the mod installed and the game running.") end
        lines[#lines + 1] = back_line(menu)
        return lines
    end }
end

-- The Start lines (the session's host, main menu): coop8_lobby_start_lines is set below (plan Task 7).
local function start_lines(menu) return coop8_lobby_start_lines and coop8_lobby_start_lines(menu) or {} end
-- The lobby (2026-12-21): the main menu's Co-op page in a session. Its details go in the header (coop8_lobby_info);
-- the host starts through "Start the game..." (the Ready check first), a guest picks Ready.
local function starts_page()
    return { title = "Start the game", build = function()
        local lines = start_lines("main")
        lines[#lines + 1] = back_line("main")
        return lines
    end }
end
coop8_lobby_starts_page = starts_page
-- (a lobby per game mode) the host's "What to play", the stage, and the mode's characters
local GAMES = { { "story", "Story", "The main game: Continue, Load Game or New Game." },
    { "rose", "Shadows of Rose", "The expansion's story: everyone plays as Rose." },
    { "merc", "The Mercenaries", "One stage as one team: the same enemies, one clock, one score." } }
local GAME_NAME = { rose = "Shadows of Rose", merc = "The Mercenaries" }
local function picked(menu, f) return function() if f() ~= false then back(menu) end end end
local function game_page(menu)
    return { title = "What to play", build = function()
        local lines, now = {}, coop8_lobby_game()
        for _, g in ipairs(GAMES) do
            lines[#lines + 1] = { label = g[2], value = now.kind == g[1] and "picked" or nil, hint = g[3],
                run = picked(menu, function() return coop8_lobby_set_game(g[1], now.stage or L.game and L.game.stage) end) }
        end
        lines[#lines + 1] = back_line(menu)
        return lines
    end }
end
local function game_line(menu)
    return { label = "What to play", value = GAME_NAME[coop8_lobby_game().kind] or "Story", hint = "Story, Shadows of Rose or The Mercenaries: for everyone in the session.",
        run = function() open(menu, game_page(menu)) end }
end
local function stage_page(menu, max)
    return { title = "Stage", build = function()
        local lines, rows, now = {}, {}, coop8_lobby_game()
        for i = 0, 11 do
            if coop8_mercs_known() and coop8_mercs_known().stages[i] then
                rows[#rows + 1] = { label = coop8_mercs_stage_name(i), value = now.stage == i and "picked" or nil,
                    hint = "Friends come along, also if they haven't unlocked it.", run = picked(menu, function() return coop8_lobby_set_game("merc", i) end) }
            end
        end
        add_paged(menu, lines, rows, "stage", max - 1)
        lines[#lines + 1] = back_line(menu)
        return lines
    end }
end
local function char_page(menu)
    return { title = "Your character", build = function()
        local lines, now = {}, coop8_mercs_char()
        for _, c in ipairs(coop8_mercs_chars()) do
            if c.open then
                lines[#lines + 1] = { label = c.name, value = now == c.key and "picked" or nil, hint = "You play as " .. c.name .. ", with their own weapons and moves.",
                    run = picked(menu, function() return coop8_mercs_set_char(c.key) end) }
            else lines[#lines + 1] = note(c.name .. " (locked)", "You haven't unlocked " .. c.name .. " in The Mercenaries yet.") end
        end
        lines[#lines + 1] = back_line(menu)
        return lines
    end }
end
local function char_line(menu)
    return { label = "Your character", value = function() return coop8_mercs_char_name() end, hint = "Who you play as in The Mercenaries.",
        run = function() open(menu, char_page(menu)) end }
end
-- the lobby's start for this mode, once everybody is ready (or "Start anyway")
local function start_game()
    local g = coop8_lobby_game()
    if g.kind == "rose" then
        if not coop8_rose_open_menu() then say("Couldn't open Shadows of Rose") end
    elseif g.kind == "merc" then
        if not coop8_mercs_start(coop8_mercs_known() and g.stage or nil) then say("Couldn't open The Mercenaries") end
    else return false end
    return true
end
local function look_line(menu)
    return { label = "Your character", value = function()
            local c = coop8_look_by_key and coop8_look_by_key(coop8_my_look or "ethan")
            return c and c.name or "Ethan"
        end, hint = "Who you are: everyone in the session sees you as them.",
        run = function()
            if coop8_look_pages then open(menu, coop8_look_pages(function(p) open(menu, p) end, function() back(menu) end)) end
        end }
end
local function host_member(s)
    for _, m in ipairs(s.members_list or {}) do if m.host then return m end end
end
-- the lobby's header: { title, lines = { "<type> - <chapter> - <difficulty>", "Players n/m" } (plain text),
-- rows = { { label, value, gold } ... } and card = { cap, head, sub, tone } (coop8_lobbyui.lua's screen) }: what isn't
-- known is left out
local function known(name) return type(name) == "string" and name ~= "" and name ~= "-" and name or nil end
function coop8_lobby_info()
    local s = coop8_session()
    local type_name = TYPE_NAME[s.type] or (s.type ~= "-" and s.type) or nil
    local parts, rows = { type_name }, {}
    if s.type == "code" and known(s.code) then parts[1] = "Code " .. s.code rows[#rows + 1] = { label = "Code", value = s.code, gold = true }
    elseif type_name then rows[#rows + 1] = { label = "Session", value = type_name } end
    local h = host_member(s)
    local host = h and known(h.name) or known(s.owner_name)
    if host then rows[#rows + 1] = { label = "Host", value = host, gold = true } end
    local g = coop8_lobby_game()
    if g.kind == "merc" then
        local stage = g.stage and coop8_mercs_stage_name(g.stage) or (s.state == "hosting" and "You pick" or (host or "The host") .. " picks") .. " it at the start"
        parts[#parts + 1] = stage rows[#rows + 1] = { label = "Stage", value = stage }
    elseif g.kind == "rose" then
        parts[#parts + 1] = GAME_NAME.rose
    elseif s.state == "hosting" then
        local ch = chapter_text()
        if ch and ch ~= "-" then parts[#parts + 1] = ch rows[#rows + 1] = { label = "Chapter", value = ch } end
    elseif s.state == "joined" and known(s.chapter) then       -- (where the host plays already)
        parts[#parts + 1] = s.chapter rows[#rows + 1] = { label = "Chapter", value = s.chapter }
    end
    if g.kind == "story" and h and h.diff then parts[#parts + 1] = h.diff rows[#rows + 1] = { label = "Difficulty", value = h.diff } end
    local players = math.max(1, #(s.members_list or {}), tonumber(s.members) or 0)
    rows[#rows + 1] = { label = "Players", value = players .. "/" .. (s.max or 2) }
    local pic
    local at, there = coop8_lobby_place_take(s.state == "hosting" and coop8_lobby_place_own(g.kind) or s.place)
    if at and g.kind ~= "merc" and (g.kind == "rose") == coop8_rose_chapter(there) then
        local playing = s.state == "joined" and known(s.chapter) ~= nil
        -- (a New Game before its first save point: the place is still the one before)
        if not playing or s.chapter == coop8_chapter_label(there) then
            pic = { id = at, cap = coop8_chapter_label(there), note = playing and "Playing now" or "Last played" }
        end
    end
    local card
    if s.state == "hosting" then
        local waiting = coop8_lobby_not_ready()
        local phase, msg = "off", nil
        if coop8_split_phase then phase, msg = coop8_split_phase() end
        if split() and (players < 2 or phase == "lost" or phase == "starting") then      -- (the link lets a closed game go only seconds later)
            card = { cap = "Split screen", head = phase == "lost" and "Player 2 is gone" or "Waiting for player 2", sub = coop8_split_word() }
        elseif phase == "failed" and msg then
            card = { cap = "Split screen", head = "Couldn't add player 2", sub = msg }
        elseif players < 2 then
            card = { cap = "Your session", head = "Waiting for players", sub = (s.type == "code" and known(s.code) and "Give your friends the code " .. s.code or "Invite a friend") .. ", or start alone: they join you later." }
        elseif #waiting > 0 then
            card = { cap = "Your session", head = "Waiting for " .. table.concat(waiting, ", "), sub = "Start when everyone is ready, or start anyway." }
        else
            card = { cap = "Your session", head = "Everyone is ready", sub = "Start when you are.", tone = "good" }
        end
    elseif s.state == "joined" then
        local who = host or "the host"
        if g.kind ~= "story" and not known(s.chapter) and not owned() then
            card = { cap = who .. "'s session", head = GAME_NAME[g.kind], sub = "You need the Winters' Expansion to join." }
        elseif known(s.chapter) and coop8_lobby_host_way(s, not coop8_rose_owned or coop8_rose_owned() == true) == "not owned" then
            card = { cap = who .. "'s session", head = who .. " is playing " .. (coop8_mercs_playing(s.chapter) and "The Mercenaries" or "Shadows of Rose"), sub = "You need the Winters' Expansion to join." }
        elseif known(s.chapter) then
            card = coop8_lobby_ready() and { cap = who .. "'s session", head = "Joining " .. who, sub = "Your game starts now.", tone = "good" }
                or { cap = who .. "'s session", head = who .. " is playing", sub = "Pick Ready to join them now." }
        elseif coop8_lobby_ready() then
            card = { cap = who .. "'s session", head = "Ready", sub = "Your game starts when " .. who .. " starts theirs.", tone = "good" }
        else
            card = { cap = who .. "'s session", head = "Not ready", sub = "Pick Ready when you're set." }
        end
    end
    return { title = GAME_NAME[g.kind] or "Co-op lobby", lines = { table.concat(parts, " - "), "Players " .. players .. "/" .. (s.max or 2) }, rows = rows, card = card, pic = pic }
end

function coop8_lobby_session_lines(menu)
    local s = coop8_session()
    local max = menu == "main" and (coop8_gamemenu_lines_max and coop8_gamemenu_lines_max("main") or 7)
        or menu == "pmenu" and (coop8_pausemenu_lines_max and coop8_pausemenu_lines_max() or 6) or 7
    local lines = {}
    -- a failure, or the host leaving, stays on the page for a while
    if s.error ~= "-" and s.error ~= L.err_seen then L.err_seen, L.err_t = s.error, os.clock() end
    if s.error == "-" then L.err_seen = nil end
    local recent = L.err_seen ~= nil and os.clock() - (L.err_t or -100) < MSG_FOR
    if split() and s.state ~= "hosting" and s.state ~= "joined" then
        lines[#lines + 1] = note("Waiting for player " .. (coop8_split_player and coop8_split_player() == 1 and s.state ~= "joining" and 2 or 1), "Their game is starting.")
        split_lines(menu, lines)
    elseif s.state == "none" or s.state == "failed" then
        if recent then
            local what = s.error == "the host left" and "The host left the session"
                or ((L.last == "join" and "Couldn't join: " or "Couldn't start the session: ") .. s.error)
            lines[#lines + 1] = note(what)
        end
        lines[#lines + 1] = { label = "Quick join", hint = "Joins the first open session found: a friend's first, then a public one.",
            run = function() open(menu, quick_page(menu, max)) end }
        lines[#lines + 1] = { label = "Search sessions", hint = "Every open session found, friends' first: pick the one to join. Or join with a code.",
            run = function() open(menu, find_page(menu, max)) end }
        lines[#lines + 1] = { label = "Host a session", hint = "You're the host and start the game. While you host, only the player in your session is linked (invite your friend).",
            run = function() open(menu, host_page(menu)) end }
        local n = #coop8_invites()
        lines[#lines + 1] = { label = "Invites", value = n > 0 and tostring(n) or "none", hint = "Sessions your friends invited you to.",
            run = function() open(menu, invites_page(menu, max)) end }
    elseif s.state == "creating" or s.state == "joining" then
        lines[#lines + 1] = note(s.state == "creating" and "Starting the session..." or "Joining the session...", "Steam is on it.")
        lines[#lines + 1] = { label = "Cancel", hint = "", run = function() coop8_net_command("session leave") end }
    elseif s.state == "hosting" and menu == "main" then
        local g = coop8_lobby_game()
        lines[#lines + 1] = { label = g.kind == "merc" and "Start the stage" or "Start the game...",
            hint = g.kind == "story" and "Continue, Load Game or New Game: everyone in the session starts with you."
                or g.kind == "rose" and "Opens its menu: New Game or Continue there, and everyone starts with you."
                or coop8_mercs_known() and "Everyone goes into the stage with you." or "Pick a stage and a character there: everyone starts with you.",
            run = function()
                local wait = coop8_lobby_wait_page(nil)
                if wait then open(menu, wait)
                elseif not start_game() then open(menu, starts_page()) end
            end }
        if g.kind == "merc" and coop8_mercs_known() then
            lines[#lines + 1] = { label = "Stage", value = coop8_mercs_stage_name(g.stage), hint = "The stages you have unlocked.",
                run = function() open(menu, stage_page(menu, max)) end }
            lines[#lines + 1] = char_line(menu)
        elseif g.kind == "story" then lines[#lines + 1] = look_line(menu) end
        if owned() then lines[#lines + 1] = game_line(menu) end
        if not split() then lines[#lines + 1] = { label = "Invite a friend", hint = "Friends with the mod who are online.",
            run = function() open(menu, invite_friend_page(menu, max)) end } end
        if not (g.kind == "merc" and coop8_mercs_known()) then lines[#lines + 1] = add_line(menu) end
        split_lines(menu, lines)
        if not split() then lines[#lines + 1] = { label = "Leave session", hint = "Ends the session.",
            run = function() coop8_net_command("session leave") say("You left the session") end } end
    elseif s.state == "joined" and menu == "main" then
        local host = s.owner_name ~= "-" and s.owner_name or "the host"
        lines[#lines + 1] = { label = "Ready", value = function() return coop8_lobby_ready() and "Ready" or "Not ready" end,
            hint = "Ready: your game starts when " .. host .. " starts theirs.",
            run = function() coop8_lobby_set_ready(not coop8_lobby_ready()) end }
        local g = coop8_lobby_game()
        if g.kind == "story" then lines[#lines + 1] = look_line(menu)
        elseif g.kind == "merc" and coop8_mercs_known() then lines[#lines + 1] = char_line(menu) end
        if not split() then lines[#lines + 1] = { label = "Leave session", hint = "Leaves the session.",
            run = function() coop8_net_command("session leave") say("You left the session") end } end
    elseif s.state == "hosting" then
        local who = s.peer ~= "-" and (name_of(s.peer) or (s.peer_name ~= "-" and s.peer_name) or "Someone") or nil
        lines[#lines + 1] = note("Session: " .. (s.type == "code" and s.code ~= "-" and s.code and "code " .. s.code or TYPE_NAME[s.type] or s.type) .. " - " .. math.max(1, s.members) .. "/" .. (s.max or 2),
            who and (who .. " is in your session.") or split() and "Player 2 isn't here: " .. coop8_split_word() or "Waiting for someone to join. You can start alone: they join you later.")
        for _, l in ipairs(start_lines(menu)) do lines[#lines + 1] = l end
        if not split() then lines[#lines + 1] = { label = "Invite a friend", hint = "Friends with the mod who are online.",
            run = function() open(menu, invite_friend_page(menu, max)) end } end
        split_lines(menu, lines)
        if not split() then lines[#lines + 1] = { label = "Leave session", hint = "Ends the session. Your game keeps going.",
            run = function() coop8_net_command("session leave") say("You left the session") end } end
    elseif s.state == "joined" then
        local host = s.owner_name ~= "-" and s.owner_name or "the host"
        lines[#lines + 1] = note("Session with " .. host, "Waiting for " .. host .. " to start: your game starts with theirs.")
        if not split() then lines[#lines + 1] = { label = "Leave session", hint = "Leaves the session. Your game keeps going.",
            run = function() coop8_net_command("session leave") say("You left the session") end } end
    end
    -- the world check's line (coop8_check.lua) while linked, if the page has a row for it
    local wl = coop8_check_session_line and coop8_check_session_line()
    local after = menu == "main" and (s.state == "none" or s.state == "failed") and 2 or 1       -- (Back; the main menu's Join a friend too)
    if wl and #lines < max - after then
        lines[#lines + 1] = note(wl, "Doors, crates and items that differ between your two worlds are found and fixed (F9: World check).")
    end
    -- a guest in play: "Catch up to the host" first (coop8_menu.lua), the page still within the list's rows (a failure's
    -- note gives way)
    if menu ~= "main" and coop8_menu_guest_now and coop8_menu_guest_now() and coop8_menu_catch_line then
        local c = coop8_menu_catch_line
        table.insert(lines, 1, { label = c.label(), hint = c.hint, run = c.run })
    end
    -- ... then, for a joiner too, "Load the host's world" (coop8_hostworld.lua, 2026-12-15)
    if menu ~= "main" and coop8_hostworld_can_ask and coop8_hostworld_can_ask() then
        local c = coop8_hostworld_line(function(p) open(menu, p) end, function() back(menu) end)
        local text, value = c.label()
        table.insert(lines, (lines[1] and lines[1].label == "Catch up to the host") and 2 or 1, { label = text, value = value, hint = c.hint, run = c.run })
    end
    if menu ~= "main" then
        for i = #lines, 2, -1 do
            if #lines <= max - 1 then break end
            if lines[i].note then table.remove(lines, i) end
        end
        for i = #lines, 1, -1 do         -- (already playing with a friend, and Search sessions finds the same ones)
            if #lines > max - 1 and lines[i].label == "Quick join" then table.remove(lines, i) end
        end
    end
    return lines
end

function coop8_lobby_root_page()
    local page
    page = { title = "Co-op", build = function()
        local lines = coop8_lobby_session_lines("main")
        local st = coop8_session().state
        page.title = (st == "hosting" or st == "joined") and "Co-op lobby" or "Co-op"
        if (st == "none" or st == "failed") and not split() then
            lines[#lines + 1] = { label = "Join a friend", hint = "Steam friends playing with the mod, outside sessions.",
                run = function() open("main", join_friend_page("main", 7)) end }
        end
        lines[#lines + 1] = back_line("main")
        -- (while a failure is shown for a moment, the list is full)
        local go = (st == "none" or st == "failed") and #lines < coop8_gamemenu_lines_max("main") and coop8_coopsave_menu_line and coop8_coopsave_menu_line()
        if go then table.insert(lines, 1, go) end
        return lines
    end }
    return page
end
coop8_lobby_pages = { host = host_page, find = find_page, code = code_page, quick = quick_page, invites = invites_page,
    invite_friend = invite_friend_page, join_friend = join_friend_page }

-- Starting together: the host (plan Task 7) ---------------------------------------------------------------------
-- The Start lines open the game's own Continue / Load Game / New Game. The friend hears nothing until the game really
-- starts loading from the menu (SceneTransitionManager.requestLoadGameJump / requestNewGameJump while not in play):
-- backing out of the load screen or the difficulty choice sends nothing. The guest always starts from its own save
-- (Continue and Load Game alike) or its own new game: "lobbystart <continue|new> - <stamp>".
local function main_menu()
    local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local go = sc and safe(sc.call, sc, "findGameObject(System.String)", "GUIMainMenu")
    return go and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("app.GUIMainMenu")) or nil
end
local function in_play() return coop8_in_play ~= nil and coop8_in_play() == true end
local MENU_TYPE = { new = 3589534347, load = 1897732989, continue = 3262971958 }   -- GUIMainMenu.getMenuType (bot B)
-- the menu types the game's own list has now: { [type] = true } (coop8_lobby_menu_types_fake stands in, bot tests)
local function menu_types()
    if type(coop8_lobby_menu_types_fake) == "table" then return coop8_lobby_menu_types_fake end
    local out = {}
    local m = main_menu()
    local l = m and safe(m.get_field, m, "selectMenuList")
    for i = 0, (l and safe(l.call, l, "get_Count") or 0) - 1 do
        local t = safe(m.call, m, "getMenuType", i)
        if t then out[t] = true end
    end
    return out
end
-- Does the game's own main menu offer a save (Continue, Load Game)? Without one it has neither (bot A, 2026-12-16). Kept
-- from the last time it was open, as there is no menu in play; nil: not seen yet, or its list isn't filled.
function coop8_lobby_menu_save()
    local t = menu_types()
    if t[MENU_TYPE.new] then coop8_menu_save_seen = t[MENU_TYPE.continue] == true or t[MENU_TYPE.load] == true end
    return coop8_menu_save_seen
end
function coop8_lobby_start_lines(menu)
    if menu ~= "main" then return {} end
    local s = coop8_session()
    local who = s.peer ~= "-" and (name_of(s.peer) or "Your friend") or "Your friend"
    local also = s.peer ~= "-" and (" " .. who .. "'s game starts too, from their own save.") or " Whoever joins later drops in."
    -- only the starts the game's own list offers now (final review 2026-11-29: a host with no save has no Continue /
    -- Load Game, and calling their handlers then was never measured)
    local types, lines = menu_types(), {}
    if types[MENU_TYPE.continue] then
        lines[#lines + 1] = { label = "Start: Continue", hint = "Continues your latest save." .. also,
            run = function() if coop8_gamemenu_call then coop8_gamemenu_call("main", "onContinue") end end }
    end
    if types[MENU_TYPE.load] then
        lines[#lines + 1] = { label = "Start: Load Game", hint = "Pick one of your saves." .. also,
            run = function() if coop8_gamemenu_call then coop8_gamemenu_call("main", "onLoadGame") end end }
    end
    if types[MENU_TYPE.new] then
        lines[#lines + 1] = { label = "Start: New Game", hint = "A new game." .. (s.peer ~= "-" and (" " .. who .. " start it too, at once, on your difficulty and view.") or ""),
            run = function() if coop8_gamemenu_call then coop8_gamemenu_call("main", "onNewGame") end end }
    end
    return lines
end
-- A start counts only from the menu (the player is the menu's own Ethan, or none during the switch), never a load in
-- play such as a death or checkpoint reload (final review 2026-11-29).
function coop8_lobby_start_gate()
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local pl = pm and safe(pm.get_field, pm, "<Player>k__BackingField")
    if not pl then return not in_play() end
    return coop8_menu_player ~= nil and coop8_menu_player(pl) == true
end
L.stamp_n = L.stamp_n or 0
-- (owner 2026-12-20) A host's New Game takes every guest in at once, on the host's difficulty and view: the start's middle
-- field carries them, "d<difficulty>v<t|f>" (GameRecordManager.getDifficulty(false): a name's hash, "Normal" is Standard;
-- the game's new game keeps what is set before its jump, bots 2026-12-20). "-" (an older host, or a Continue): as before.
function coop8_lobby_new_field(diff, tps)
    diff = math.tointeger(tonumber(diff))
    if not diff or diff <= 0 or diff > 0xffffffff or type(tps) ~= "boolean" then return "-" end
    return string.format("d%dv%s", diff, tps and "t" or "f")
end
function coop8_lobby_new_params(field)
    local d, v = tostring(field or ""):match("^d(%d+)v([tf])$")
    d = math.tointeger(tonumber(d))
    if not d or d <= 0 or d > 0xffffffff then return nil end
    return { diff = d, tps = v == "t" }
end
local DIFF_NAMES = { [2081395632] = "Casual", [1948795948] = "Standard", [4054003385] = "Hardcore" }
local function host_new_field()
    local grm = sdk.get_managed_singleton("app.GameRecordManager")
    local diff = grm and safe(grm.call, grm, "getDifficulty", false)
    return coop8_lobby_new_field(diff, tps_choice() == true)
end
-- Our own member data (the co-op lobby, 2026-12-21): character, view, ready, difficulty and the mod's version, as
-- "session me <key> <value>" lines (CoopNet keeps them and sets them on every lobby entered). Only what changed is sent.
local ME_KEYS = { "look", "view", "ready", "diff", "ver" }
local function me_norm(k, v)
    if k == "ready" then return v == true and "1" or "0" end
    if v == nil or v == "" then return "-" end
    return tostring(v)
end
function coop8_lobby_me_lines(state, last)
    local out = {}
    for _, k in ipairs(ME_KEYS) do
        local v = me_norm(k, state[k])
        if last == nil or me_norm(k, last[k]) ~= v then out[#out + 1] = "session me " .. k .. " " .. v end
    end
    return out
end
-- Ready: a guest's, false on joining, whenever a game starts or we're back at the menu, and on a reload
L.ready = false
function coop8_lobby_ready() return L.ready == true end
local function me_step()
    local s = coop8_session()
    -- (a bot test's stand-in session has no Steam lobby: nothing to send)
    if (s.state ~= "hosting" and s.state ~= "joined") or type(coop8_session_fake) == "table" then L.me_sent, L.me_lobby = nil, nil return end
    if s.lobby ~= L.me_lobby then L.me_sent, L.me_lobby = nil, s.lobby end
    local grm = sdk.get_managed_singleton("app.GameRecordManager")
    local diff = grm and safe(grm.call, grm, "getDifficulty", false)
    local state = { look = coop8_lobby_look(), view = mode_text(), ready = L.ready == true,
        diff = DIFF_NAMES[math.tointeger(tonumber(diff)) or -1] or "-", ver = coop8_version or "-" }
    for _, line in ipairs(coop8_lobby_me_lines(state, L.me_sent)) do coop8_net_command(line) end
    L.me_sent = state
end
-- Our view, first or third person (owner 2026-12-21: "when you click your POV icon in the co op lobby it changes which
-- POV you use"): at the main menu only, in the game's own two places - the record its View Mode screen starts on, and
-- the flag its Continue goes by - and to the friends' lobby at once. In play the view is the game's: nil.
function coop8_lobby_view() local v = mode_text() return v ~= "-" and v or nil end
function coop8_lobby_set_view(tps)
    if in_play() or L.guest or (coop8_lobby_loading and coop8_lobby_loading()) then return nil end      -- (not under a start already on its way)
    local grm, stm = sdk.get_managed_singleton("app.GameRecordManager"), sdk.get_managed_singleton("app.SceneTransitionManager")
    if not (grm and stm) then return nil end
    tps = tps == true
    pcall(grm.call, grm, "setTPSMode", tps)
    pcall(stm.call, stm, "set_isBootTPSModeFlg", tps)
    if tps_choice() ~= tps then log("our view couldn't be changed") return nil end
    log("our view: " .. (tps and "third" or "first") .. " person")
    pcall(me_step)
    return tps and "tps" or "fps"
end
function coop8_lobby_set_ready(on)
    -- (a mode of the expansion can't be joined without it)
    L.ready = on == true and (coop8_session().state ~= "joined" or coop8_lobby_game().kind == "story" or owned())
    L.dropin_tried = false               -- (each Ready picked may go in once)
    pcall(me_step)
end
function coop8_lobby_not_ready()
    local s = coop8_session()
    local out = {}
    if s.state ~= "hosting" then return out end
    for _, m in ipairs(s.members_list or {}) do
        if not m.host and not m.me and m.ready ~= true then out[#out + 1] = m.name or "your friend" end
    end
    return out
end
-- The Ready check (the co-op lobby, 2026-12-21): a host's start from the main menu - the lobby's or the game's own
-- Continue / Load Game / New Game - waits while a guest isn't Ready: a page says who, with "Start anyway". The start
-- then says whether it was "anyway" (a 4th field, 1|0); a guest who isn't ready follows only that. A 3-field start is
-- an older host's: followed as before.
function coop8_lobby_start_allowed(ready, anyway) return ready == true or anyway == true end
function coop8_lobby_parse_start(text)
    local kind, field, stamp, any = tostring(text):match("^lobbystart (%S+) (%S+) (%S+) ([01])$")
    if kind then return kind, field, stamp, any == "1" end
    kind, field, stamp = tostring(text):match("^lobbystart (%S+) (%S+) (%S+)$")
    if kind then return kind, field, stamp, true end
    return nil
end
-- Picking Ready while the host already plays: in we go, as by the session list's "playing" (review 2026-12-21: a guest who
-- wasn't ready at the start, or joined between it and the host being in, had no way in but to leave the session: the
-- start is said once). Pure.
function coop8_lobby_dropin(st)
    return st.state == "joined" and st.menu == true and st.ready == true and not st.busy and not st.tried
        and st.chapter ~= nil and st.chapter ~= "" and st.chapter ~= "-"
end
-- The main menu opens on the lobby, once per arrival at the menu; a page that is up already (the session was started or
-- joined from it) counts, so Back stays back. "open" / "mark" (it counts now) / nil. Pure.
function coop8_lobby_open_rule(st)
    if not st.session or not st.menu_since or st.opened == st.menu_since then return nil end
    if st.page == "page" then return "mark" end
    if st.busy or st.page ~= "game" or st.now - st.menu_since < 0.5 then return nil end
    return "open"
end
-- A start's lines: today's, and the one v0.5.19 and older know (they ignored the first and stayed at the menu). The same
-- stamp: a game that knows both takes the first. Pure.
function coop8_lobby_start_texts(kind, field, stamp, anyway)
    local old = "lobbystart " .. kind .. " " .. field .. " " .. stamp
    return { old .. (anyway and " 1" or " 0"), old }
end
function coop8_lobby_follow_decision(kind, anyway)
    return coop8_lobby_start_allowed(coop8_lobby_ready(), anyway) and "follow" or "not ready"
end
function coop8_lobby_wait_page(method)
    L.anyway = false                     -- (each press asks again)
    if #coop8_lobby_not_ready() == 0 then return nil end
    return { title = "Not everyone is ready", build = function()
        local names = coop8_lobby_not_ready()
        local lines = {}
        lines[1] = note(#names > 0 and ("Waiting for " .. table.concat(names, ", ")) or "Everyone is ready",
            "They pick Ready in their Co-op lobby.")
        lines[#lines + 1] = { label = #names > 0 and "Start anyway" or "Start", hint = #names > 0 and
            "Starts now for everyone, ready or not." or "Everyone is ready.",
            run = function()
                L.anyway = #coop8_lobby_not_ready() > 0
                if method == nil then                                    -- (the lobby's own start)
                    if not start_game() then open("main", starts_page()) end
                elseif coop8_gamemenu_call then coop8_gamemenu_call("main", method) end
            end }
        lines[#lines + 1] = back_line("main")
        return lines
    end }
end
coop8_gamemenu_start_gate = function(method)
    if coop8_lobby_gen ~= GEN or in_play() then return nil end
    return coop8_lobby_wait_page(method)
end
local function send_start(kind, rose_new, field_given)            -- (kind "rose": Shadows of Rose, coop8_rose.lua; "merc": coop8_mercs.lua) -> its stamp
    if coop8_lobby_gen ~= GEN or coop8_session().state ~= "hosting" or not coop8_lobby_start_gate() then return end
    if kind ~= "merc" and coop8_mercs_drop_start then coop8_mercs_drop_start("another start") end
    L.started = coop8_lobby_started_game(kind, field_given)
    local now = os.clock()
    if kind ~= "merc" and L.sent_start_t and now - L.sent_start_t < 10 and now >= L.sent_start_t then return end   -- one start, one event
    L.sent_start_t = now
    L.stamp_n = L.stamp_n + 1
    local field = field_given or kind == "new" and host_new_field() or "-"
    if kind == "rose" then field = coop8_rose_field(rose_new == true, coop8_rose_difficulty()) end
    local stamp = string.format("%d%03d", os.time(), L.stamp_n % 1000)
    local texts = coop8_lobby_start_texts(kind, field, stamp, L.anyway == true)
    L.anyway = false
    if coop8_send_event then for _, text in ipairs(texts) do coop8_send_event(text) end end
    log("sent " .. texts[1])
    return stamp
end
coop8_lobby_send_start = send_start
for _, mt in ipairs(sdk.find_type_definition("app.SceneTransitionManager"):get_methods()) do
    local n = mt:get_name()
    local rose = n:find("Ch10$") ~= nil
    if n == "requestLoadGameJump" or n == "requestNewGameJump" or n == "requestLoadGameJumpCh10" or n == "requestNewGameJumpCh10" then
        sdk.hook(mt, function(args)
            if coop8_lobby_gen ~= GEN then return end
            local new = n:find("New", 1, true) ~= nil
            local ok, err = pcall(send_start, rose and "rose" or new and "new" or "continue", new)
            if not ok then log("start error: " .. tostring(err)) end
        end, function(r) return r end)
    end
end

-- Starting together: the guest (plan Task 8) --------------------------------------------------------------------
-- coop8_ghost.lua reads the friend's events only in play; at the menu this reads coopnet_rx.txt itself (5 times a
-- second), acts on "lobbystart" only, never on one from before we joined the session, and never changes coop8_ev_ack
-- (in play the ghost hands them all out again: a start already handled is skipped then). A start that arrives in play
-- leaves the game alone and says so once.
local CONTINUE_TYPE = MENU_TYPE.continue
L.handled = L.handled or {}
-- Has this player a save of the main story? The menu offers Continue only with an autosave; a guest's co-op saves are in the player's slots,
-- so a friend who only ever played as a guest has Load Game and no Continue (2026-12-26: they stayed at the menu, "no save to continue").
-- Load Game may be there for the other story's saves only: the table of slots says (nil: not read). Pure.
function coop8_lobby_saved(continue, load, stamps) return continue == true or load == true and stamps ~= nil and next(stamps) ~= nil end
local function has_save()
    local t = menu_types()
    return coop8_lobby_saved(t[CONTINUE_TYPE], t[MENU_TYPE.load], coop8_coopsave_stamps and safe(coop8_coopsave_stamps))
end
local function tps_now() return tps_choice() == true end
local function to_game_list() for _ = 1, 8 do if coop8_gamemenu_state and coop8_gamemenu_state("main") == "page" then coop8_gamemenu_back("main") end end end
-- The host's New Game, followed at once (no question, no difficulty screen): their difficulty and view, the game's own
-- new-game jump. Its checkpoints don't go to our autosave: a co-op world with no co-op save yet (a typewriter save in an
-- empty slot makes one), as when joining the host's world.
-- (whose co-op game it is goes by their Steam id, as everywhere: the name was noted till 2026-12-22, and the save not found again)
function coop8_lobby_guest_host(name) return coop8_coopsave_host and coop8_coopsave_host() or name end
local function guest_new_auto(host, params)
    to_game_list()
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    local grm = sdk.get_managed_singleton("app.GameRecordManager")
    if not (stm and grm) then say("Couldn't start " .. host .. "'s new game: pick New Game") return end
    pcall(grm.call, grm, "setDifficulty", params.diff, false)
    pcall(grm.call, grm, "setDifficultyForTakeOver", params.diff)
    pcall(grm.call, grm, "setTPSMode", params.tps)
    coop8_lobby_auto_new_t = os.clock()                  -- (coop8_own_new_game: a new game of ours, from the menu)
    local ok = pcall(stm.call, stm, "requestNewGameJump", "Chapter1", true)
    -- (the jump puts the view of the last game played here in this flag; bot A, 2026-12-16)
    if ok then pcall(stm.call, stm, "set_isBootTPSModeFlg", params.tps) end
    if not ok then say("Couldn't start " .. host .. "'s new game: pick New Game") return end
    if coop8_coopsave_enter then coop8_coopsave_enter(coop8_lobby_guest_host(host), nil, false, true) end
    if coop8_hostworld then coop8_hostworld.host = host end               -- (for the words of a Restart there)
    L.guest = { phase = "loading", t = os.clock(), host = host }
    local dn = DIFF_NAMES[params.diff]
    say("Starting " .. host .. "'s new game" .. (dn and (" on " .. dn) or "") .. (params.tps and " (third person)" or " (first person)"))
    log("guest: a new game with the host: difficulty " .. tostring(params.diff) .. ", " .. (params.tps and "third" or "first") .. " person")
end
local function guest_new(host)
    to_game_list()
    if coop8_gamemenu_call then coop8_gamemenu_call("main", "onNewGame") end
    say("Starting a new game with " .. host .. ": pick the difficulty")
end
-- (split screen's player 2 can't join again by themselves: their Ready picked anew tries once more)
local function AGAIN() return coop8_split_linked and coop8_split_linked() and ". Pick Ready twice to try again." or ". Leave the session and join again." end
local function ask_page(host)
    return { title = "Co-op", asks = true, build = function()
        return {
            { label = "Start a new game", hint = "Start a new game with " .. host .. "? Your autosave will be replaced.",
              run = function() L.asking = nil guest_new(host) end },
            { label = "Not now", hint = "Stay here. You can start on your own, or join " .. host .. " later.",
              run = function() L.asking = nil coop8_gamemenu_back("main") end },
        }
    end }
end
-- The main menu's own "Continue: Yes" handler, called on its own: it loads the latest save in the player's remembered
-- first / third person (GameRecordManager.isTPSMode) and opens no question box. (Bots 2026-11-29: the old
-- StartLoadAuto + requestLoadGameJump(true) put a third person player in first person on a black screen, on the
-- prologue's save; the menu's handler went StartLoad -> requestLoadGameJump and came in third person, drawn.)
-- (2026-12-15) The host's world first (coop8_hostworld.lua; F9: Joining): it is asked for, and once it is here - or can't
-- be had - this runs again from follow_start, with L.world saying which. The same Continue then loads it.
local start_as_guest, follow_start     -- (below)
local WORLD_FOR = 90                   -- s a world that came (or didn't) counts for the start
-- bare: a guest with no save at all (2026-12-16): the host's world is all there is to load, whatever F9's Joining says.
local function guest_continue(host, bare)
    local w = L.world
    L.world = nil
    if w and (w.host ~= host or os.clock() - w.t > WORLD_FOR) then w = nil end
    if not w and (bare or coop8_join_world ~= "own") and coop8_hostworld_ask then
        L.guest = { phase = "world", t = os.clock(), said = os.clock(), host = host }
        say("Getting " .. host .. "'s world...")
        coop8_hostworld_ask("starting with the host", host, function(ok, why)
            L.guest = nil
            if coop8_session().state ~= "joined" or in_play() then return end
            if coop8_hostworld_other_story and coop8_hostworld_other_story(why) then        -- (they went on to the other story: still Ready, we follow them there)
                log("the host's world is of another story: following them there")
                L.dropin_tried = nil
                if not coop8_lobby_ready() then say(host .. " went on to another story: pick Ready to join them") end
                return
            end
            L.world = { ok = ok, why = why, host = host, t = os.clock() }
            follow_start("continue", host, ok and "the host's world is here" or "no host's world (" .. tostring(why) .. ")", "is playing")
        end, "main")
        return
    end
    to_game_list()
    local tps = tps_now()
    if bare then
        local function no(why)
            L.guest = nil
            say("Couldn't get " .. host .. "'s world: " .. tostring(why) .. AGAIN())
        end
        if not (w and w.ok) then return no(w and w.why or "no answer from their game") end
        L.guest = { phase = "loading", t = os.clock(), host = host, bare = true }
        say("Loading " .. host .. "'s world...")
        if not coop8_hostworld_load_bare(tps, false, function(ok) if not ok then no("it couldn't be read") end end) then no("it couldn't be read") end
        return
    end
    local theirs = w ~= nil and w.ok and coop8_hostworld_arm(false)
    if coop8_coopsave_aim then coop8_coopsave_aim(theirs and "coop" or "own", theirs and coop8_hostworld.text_host or nil) end
    local ok                              -- (coop8_coopsave_continue: the game's New Game+ question goes to the aimed save)
    if coop8_coopsave_continue then ok = coop8_coopsave_continue()
    else ok = coop8_gamemenu_call ~= nil and coop8_gamemenu_call("main", "onContinueDecide") == true end
    if not ok and coop8_coopsave_load_next then coop8_coopsave_load_next(nil) end
    if theirs and not ok then coop8_hostworld_disarm("Continue didn't start") theirs = false end
    L.guest = { phase = "loading", t = os.clock(), host = host }
    if theirs then say("Loading " .. host .. "'s world...")
    elseif w then say("Starting from your own save: " .. tostring(w.why))
    else say("Starting with " .. host .. "... (your latest save)") end
    log("guest: loading " .. (theirs and "the host's world" or "our latest save") .. ", ok=" .. tostring(ok) .. (tps and " (third person)" or " (first person)"))
end
-- A screen of the game's over the main menu (options, the difficulty choice, the load screen, a question): the guest's
-- start waits for it to close (review 2026-11-29: the jump under an open one tore it down, never measured). The name
-- of the one drawing, false when none, nil when the screens can't be read this time (bots 2026-11-29: the game's
-- findComponents gave nil for a frame every second or two; read as "none", a start went ahead under Options).
-- (bot B, 2026-11-29: Options, the difficulty choice and the first / third person one after it, the load screen, the
-- game's question box, a loading screen; the main menu stays drawn under each. Bot A, 2026-11-30: Bonuses is
-- GUIBonusMenuGE, the main menu drawn under it too: any GUIBonus... counts, review 2026-11-30)
local OVER_MENU = { GUIOption = true, GUIDifficulty = true, GUIPlayerCameraType = true, GUISaveLoad = true,
    GUIDialog = true, GUISceneLoading = true, GUIBonusMenuGE = true, GUIBonusMenu = true }
local function over_menu_name(name) return OVER_MENU[name] == true or name:find("^GUIBonus") ~= nil end
-- The title screen still closing counts too (bots 2026-12-17): the main menu is drawn the moment the title is pressed, while the
-- title is still going away. A game started from here (not from the menu's own code) 0.1 s after the press left it half
-- destroyed: the next trip to the main menu took it again, it finished, and the game stayed black (10 of 50 trips by script;
-- starts 1.2 s after were fine). (The title itself stays, hidden, while the menu is up: Back goes to it.) So a start waits till
-- the menu has been there MENU_SETTLE s (L.menu_since, noted every 0.2 s below). Nothing is said.
local TITLE_CLOSING, MENU_SETTLE = "the title screen", 1.5
-- for a start from one of the mod's own pages (coop8_coopsave.lua's "Continue co-op game")
function coop8_lobby_menu_settled() return L.menu_since ~= nil and os.clock() - L.menu_since >= MENU_SETTLE end
local function screens_over()
    local sc = safe(sdk.call_native_func, sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local arr = sc and safe(sc.call, sc, "findComponents(System.Type)", sdk.typeof("via.gui.GUI"))
    local els = arr and safe(function() return coop8_elements(arr) end)
    if not els then return nil end
    for _, g in ipairs(els) do
        local go = safe(g.call, g, "get_GameObject")
        local name = go and safe(go.call, go, "get_Name")
        if name and over_menu_name((name:gsub("^GUICh10", "GUI"))) and safe(go.call, go, "get_DrawSelf") == true and safe(g.call, g, "get_Enabled") == true then
            return name
        end
    end
    local mm = main_menu()
    if mm and safe(mm.get_field, mm, "<isOpenedLoadMenu>k__BackingField") == true then return "the load screen" end
    return false
end
coop8_lobby_screens_over = screens_over                -- (coop8_rose.lua: the same at the expansion's own menu)
local function screen_over_menu()
    if not L.menu_since or os.clock() - L.menu_since < MENU_SETTLE then return TITLE_CLOSING end
    return screens_over()
end
-- A load running here: the save being read, or a scene transition (the player's own start, from a question box they
-- just answered, the load screen, the difficulty choice...). Review 2026-11-30: between that screen closing and the
-- loading screen showing, a waiting start saw "nothing open" and ran the guest's own Continue on top of it.
local function loading_now()
    local H = sdk.find_type_definition("app.SaveLoadHelper")
    local m = H and H:get_method("IsNowLoad")
    if m and safe(m.call, m, nil) == true then return true end
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    return stm ~= nil and safe(stm.call, stm, "get_isRunningTransition") == true
end
coop8_lobby_loading = loading_now
local DEFER_MAX = 60                   -- s a start waits for the screen over the main menu to close
local UNREAD_MAX = 10                  -- reads in a row (2 s) the screens can't be read: then taken as none, as before
local AUTO_MENU_MAX = 120             -- s a guest in play has to get back to the main menu for the host's new game
local TITLE_SETTLE = 1.5
local function on_lobbystart(kind, stamp, n, field, anyway)
    if L.handled[stamp] then return end
    L.handled[stamp] = true
    local s = coop8_session()
    local host = s.owner_name ~= "-" and s.owner_name or "the host"
    if s.state ~= "joined" then log("lobbystart " .. kind .. " " .. stamp .. ": not a guest in a session, ignored") return end
    if L.prev_state ~= "joined" then log("lobbystart " .. stamp .. ": arrived as we joined, ignored") return end
    if n and n <= (L.joined_n or 0) then log("lobbystart " .. stamp .. ": from before we joined, ignored") return end
    -- (at the expansion's own menu there is no Ready to pick: being there is enough for a start of hers)
    if coop8_lobby_follow_decision(kind, anyway ~= false) ~= "follow" and not (kind == "rose" and coop8_rose_menu())
            and not (kind == "merc" and coop8_mercs_here()) then
        log("lobbystart " .. kind .. " " .. stamp .. ": we weren't ready, not followed")
        say(host .. " started without you: you weren't ready. Pick Ready to join them.")
        return
    end
    local params = kind == "new" and coop8_lobby_new_params(field) or kind == "rose" and coop8_rose_params(field)
        or kind == "merc" and coop8_mercs_params(field) or nil
    if kind == "merc" then params.id = stamp end
    if kind == "merc" and coop8_mercs_here() then coop8_mercs_follow(host, params) return end       -- (at its menu, or in a stage of our own)
    -- (review 2026-12-22: a newer start while our game is still on its way to the main menu was lost, and the old one followed)
    if L.auto_menu and (params or kind == "continue") and (kind ~= "merc" and kind ~= "rose" or coop8_rose_owned()) then
        L.auto_menu = { kind = kind, host = host, params = params, t = os.clock(), press_t = L.auto_menu.press_t, doing = "started",
            what = "lobbystart " .. kind .. " " .. stamp .. " from " .. host .. " (instead of their last one)" }
        log(L.auto_menu.what)
        return
    end
    if in_play() then
        if params and (kind == "new" or (params.new or kind == "merc") and coop8_rose_owned()) then
            -- (owner 2026-12-20: everyone is pulled in) our game goes to the main menu, and starts it from there
            L.auto_menu = { kind = kind, host = host, params = params, t = os.clock(), what = "lobbystart " .. kind .. " " .. stamp .. " from " .. host }
            local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
            local ok = stm ~= nil and pcall(stm.call, stm, "requestMainMenuJump", false)
            say(host .. (kind == "merc" and " started The Mercenaries: joining" or " started a new game: joining it"))
            log("the host's new game, while we play: to the main menu, ok=" .. tostring(ok))
            if not ok then L.auto_menu = nil say("Couldn't leave this game: quit to the main menu to join " .. host) end
            return
        end
        say(host .. " started from the menu: you're already playing") return
    end
    follow_start(kind, host, "lobbystart " .. kind .. " " .. stamp .. " from " .. host, "started", params)
end
-- Follow the host from the main menu: at once, or once the screen over it closes (L.deferred). what: for the log;
-- doing: what the host did, for the words on screen ("started", "is playing").
follow_start = function(kind, host, what, doing, params)
    if kind == "rose" and coop8_rose_menu() and not L.guest then         -- (already at the expansion's own menu)
        log(what .. " (at the expansion's menu)")
        start_as_guest(kind, host, params)
        return
    end
    local mm = main_menu()
    local mgo = mm and safe(mm.call, mm, "get_GameObject")
    if not (mgo and safe(mgo.call, mgo, "get_DrawSelf") == true) or L.guest then
        log(what .. ": not at the main menu (loading?), ignored") return
    end
    local over = screen_over_menu()
    -- (the game's own Bonuses page, where a run of The Mercenaries ends: the mode is started from there anyway)
    if kind == "merc" and over == "GUIBonusMenuGE" then over = false end
    if over == false and loading_now() then
        log(what .. ": a load is running here (the player's own start), ignored") return
    end
    if over ~= false then
        L.deferred = { kind = kind, host = host, t = os.clock(), unread = 0, params = params }
        if over == TITLE_CLOSING then
            log(what .. ": the title screen is still closing: waiting for it")
        elseif over then
            log(what .. ": " .. over .. " open: waiting for it to close")
            say(host .. " " .. (doing or "started") .. ": close this screen to follow")
        else
            log(what .. ": the screens can't be read now: again in a moment")
        end
        return
    end
    log(what)
    L.dropin_tried = true                -- (this Ready is used up, however the start goes)
    start_as_guest(kind, host, params)
end
-- The stage of The Mercenaries we are on the way to: the host restarted it (id: its new run) or left it (nil). Left: we were Ready
-- for it and gave up our own game, so we stay Ready, and our game still goes all the way to the main menu (auto_menu's wait): the
-- host's next start takes us along (bots 2026-12-22: it came 1 s later, and we sat at the title screen, not Ready).
function coop8_lobby_merc_change(run, id)
    for _, key in ipairs({ "auto_menu", "deferred" }) do
        local D = L[key]
        if D and D.kind == "merc" and D.params and D.params.id == run then
            if id then D.params.id = id
            else
                L[key] = key == "auto_menu" and { kind = "merc", wait = true, host = D.host, t = os.clock(), press_t = D.press_t, title_t = D.title_t } or nil
                -- (our game over already, but not noted yet, twice a second below: that note would take our Ready; bots 2026-12-22)
                L.ready, L.keep_ready, L.dropin_tried = true, in_play() == true or L.was_playing == true, false
                pcall(me_step)
                say(D.host .. " left the stage: you join their next one")
            end
        end
    end
end
-- which start a host who plays already means: their story (the session's chapter)
local function playing_kind(chapter)
    if coop8_rose_playing and coop8_rose_playing(chapter) then return "rose", coop8_rose_params("-") end
    if coop8_mercs_playing and coop8_mercs_playing(chapter) then return "merc", coop8_mercs_params("-") end
    return "continue", nil
end
-- In play in one story, the host in the other (Shadows of Rose, the main one): our game goes to the main menu and starts theirs
-- from there, as for a guest who picks Ready while the host plays. s: the session. -> the kind of start, "not owned", nil. Pure.
function coop8_lobby_host_way(s, owned)
    if s.state ~= "joined" or not s.chapter or s.chapter == "-" or s.chapter == "" then return nil end
    local merc = coop8_mercs_playing ~= nil and coop8_mercs_playing(s.chapter)
    if not merc and not (coop8_rose_playing and coop8_rose_playing(s.chapter)) then return "continue" end
    return owned and (merc and "merc" or "rose") or "not owned"
end
function coop8_lobby_to_host()
    local s = coop8_session()
    local way = coop8_lobby_host_way(s, coop8_rose_owned ~= nil and coop8_rose_owned() == true)
    if not way or not in_play() then return false end
    local host = s.owner_name ~= "-" and s.owner_name or "the host"
    if way == "not owned" then say(host .. " is playing " .. s.chapter:gsub(" %d.*$", "") .. ": you need the Winters' Expansion to join them") return true end
    local kind, params = playing_kind(s.chapter)
    L.auto_menu = { kind = kind, host = host, params = params, t = os.clock(), doing = "is playing", what = "the host's world, in another story (" .. s.chapter .. ")" }
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    if not (stm ~= nil and pcall(stm.call, stm, "requestMainMenuJump", false)) then L.auto_menu = nil return false end
    say("Joining " .. host .. " in " .. s.chapter .. "...")
    log("the host is in another story: to the main menu, then " .. kind)
    return true
end
local function dropin_step(now)
    local s = coop8_session()
    if not coop8_lobby_dropin({ state = s.state, menu = L.menu_since ~= nil and now - L.menu_since >= MENU_SETTLE, ready = L.ready == true,
            chapter = s.chapter, busy = L.guest ~= nil or L.deferred ~= nil or L.auto_menu ~= nil, tried = L.dropin_tried }) then return end
    L.dropin_tried = true
    local host = s.owner_name ~= "-" and s.owner_name or "the host"
    local kind, params = playing_kind(s.chapter)
    follow_start(kind, host, "ready while " .. host .. " plays (" .. tostring(s.chapter) .. "): starting our game", "is playing", params)
end
-- A session joined from the main menu while its host plays (the session list's chapter wasn't "-"): our game starts
-- from our latest save at once, as if we had picked Continue (owner 2026-11-30); a player who surely has no saves goes
-- straight into the host's world, one who may have some is asked. A host at the menu is followed when they start
-- (lobbystart, above). Pure part, for the tests:
-- "start" / "no" (why).
local JOIN_ASK_MAX = 60                -- s from picking the session to being in it
function coop8_lobby_join_action(ask, now, playing)
    if not ask then return "no", "not joined from a session list" end
    if now - ask.t > JOIN_ASK_MAX or now < ask.t then return "no", "joined too long after it was picked" end
    if playing then return "no", "already playing" end
    local ch = tostring(ask.chapter or "-")
    if ch == "-" or ch == "" then return "no", "the host is at the menu" end
    return "start", "the host is playing (" .. ch .. ")"
end
local function join_started(now)
    local ask = L.join_ask
    L.join_ask = nil
    local s = coop8_session()
    if ask and s.lobby ~= "-" and tostring(ask.lobby) ~= tostring(s.lobby) then        -- (another session than the one picked)
        log("joined: our game waits (not the session picked from the list)")
        return
    end
    local act, why = coop8_lobby_join_action(ask, now, in_play())
    if act ~= "start" then if ask then log("joined: our game waits (" .. why .. ")") end return end
    local host = s.owner_name ~= "-" and s.owner_name or "the host"
    local kind, params = playing_kind(ask.chapter)
    follow_start(kind, host, "joined " .. host .. "'s session: " .. why .. ": starting our game", "is playing", params)
end
-- the start waiting for a screen over the main menu: done when it closes, dropped after DEFER_MAX s, on leaving the
-- session or once playing
local function auto_menu_step()
    local A = L.auto_menu
    if not A then return end
    -- the clock read here, as in deferred_step below: the way may have been noted later in this same frame (bots 2026-12-24: it was given
    -- up at once then, one time in three, and the host's next start was ignored)
    local now = os.clock()
    if coop8_session().state ~= "joined" or now - A.t > AUTO_MENU_MAX or now < A.t then
        L.auto_menu = nil
        log("the host's new game: not back at the main menu in time, given up")
        return
    end
    if in_play() then return end
    if not L.menu_since then
        -- the game's way back lands on the title screen ("press any key", bots 2026-12-20): pressed for the player once the
        -- title has been up TITLE_SETTLE s (nothing loading), at most every 2 s, as the title's own press does (onMainMenu)
        local sc = safe(sdk.call_native_func, sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
        local tgo = sc and safe(sc.call, sc, "findGameObject(System.String)", "GUITitle")
        local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
        local up = tgo ~= nil and safe(tgo.call, tgo, "get_DrawSelf") == true
            and not (stm and safe(stm.call, stm, "get_isRunningTransition") == true)
        if not up then A.title_t = nil return end
        A.title_t = A.title_t or now
        if now - A.title_t < TITLE_SETTLE or now - (A.press_t or -100) < 2 then return end
        A.press_t = now
        local t = safe(tgo.call, tgo, "getComponent(System.Type)", sdk.typeof("app.GUITitle"))
        local ok = t ~= nil and pcall(t.call, t, "onMainMenu")
        log("the host's new game: the title screen pressed, ok=" .. tostring(ok))
        return
    end
    if now - L.menu_since < MENU_SETTLE then return end
    L.auto_menu = nil
    if A.wait then log("back at the main menu, ready for " .. A.host .. "'s next start") return end
    follow_start(A.kind or "new", A.host, A.what .. " (back at the main menu)", A.doing or "started a new game", A.params)
end
L.auto_step = auto_menu_step      -- (dev test t_auto_menu_clock)
local function deferred_step()
    local D = L.deferred
    if not D then return end
    if coop8_session().state ~= "joined" or in_play() then L.deferred = nil return end
    -- the player started on their own meanwhile (the main menu gone; or, below, a load running once nothing is open
    -- over the menu any more): the usual join puts the two of them together; nothing to start, nothing to say
    -- (review 2026-11-30)
    local mm = main_menu()
    local mgo = mm and safe(mm.call, mm, "get_GameObject")
    if not (mgo and safe(mgo.call, mgo, "get_DrawSelf") == true) then
        L.deferred = nil
        log("the player started on their own: " .. D.host .. "'s start isn't followed")
        return
    end
    if L.guest then return end
    -- the clock read here, not the frame's: the start is put here later in that same frame (bots 2026-11-29: the
    -- frame's time was before it, so it was dropped at once)
    local now = os.clock()
    local late = now - D.t > DEFER_MAX or now < D.t
    local function give_up()
        L.deferred = nil
        say("Didn't follow " .. D.host .. "'s start: pick Continue to join them")
    end
    local over = screen_over_menu()
    if over == nil then
        D.unread = (D.unread or 0) + 1
        if D.unread < UNREAD_MAX then if late then give_up() end return end
    elseif over then D.unread = 0 if late then give_up() end return end
    -- (the load screen reads its saves while it is open: a load counts only once nothing is open over the menu)
    if loading_now() then
        L.deferred = nil
        log("the player started on their own: " .. D.host .. "'s start isn't followed")
        return
    end
    if late then give_up() return end
    L.deferred = nil
    log("the screen over the main menu closed: following " .. D.host .. "'s start")
    start_as_guest(D.kind, D.host, D.params)
end
-- How a guest follows. kind: what the host did; saved: the menu offers Continue; none: surely no saves at all. Pure.
function coop8_lobby_guest_way(kind, saved, none, params)
    if kind == "new" and params then return "auto_new" end
    if kind == "new" then return saved and "ask_new" or "new" end
    return saved and "continue" or none and "bare" or "ask"
end
-- (coop8_rose.lua: a start of hers under way here; nil: over)
-- What our game at the menu is doing about the host's: "ask" (a page of ours waits for an answer), "start" (on its way in), nil (split screen)
function coop8_lobby_under_way()
    if L.guest or L.deferred or L.auto_menu then return "start" end
    return coop8_gamemenu_asks ~= nil and coop8_gamemenu_asks("main") and "ask" or nil
end
function coop8_lobby_guest_phase(phase, host) L.guest = phase and { phase = phase, t = os.clock(), host = host } or nil end
start_as_guest = function(kind, host, params)
    if kind == "rose" then return coop8_rose_follow(host, params) end
    if kind == "merc" then return coop8_mercs_follow(host, params) end
    local saved = has_save()
    local way = coop8_lobby_guest_way(kind, saved, not saved and coop8_coopsave_none ~= nil and safe(coop8_coopsave_none) == true, params)
    if way == "auto_new" then guest_new_auto(host, params)
    elseif way == "new" then guest_new(host)
    elseif way == "ask_new" then
        L.asking = true
        to_game_list()
        if coop8_gamemenu_open then coop8_gamemenu_open("main", ask_page(host)) end
        say(host .. " is starting a new game")
    elseif way == "continue" then guest_continue(host)
    elseif way == "bare" then guest_continue(host, true)
    else
        L.asking = true
        to_game_list()
        if coop8_gamemenu_open then coop8_gamemenu_open("main", ask_page(host)) end
        say(host .. " started: you have no save to continue")
    end
end
coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_lobby_gen ~= GEN then return end
    local kind, field, stamp, anyway = coop8_lobby_parse_start(text)
    if kind then on_lobbystart(kind, stamp, nil, field, anyway) end
end
-- the newest event's number; the starts among them; the talk about the host's world (coop8_hostworld.lua, 2026-12-15)
local function parse_events(text)
    local in_v, newest = false, 0
    local found, world, mercs = {}, {}, {}
    for line in text:gmatch("[^\n]+") do
        if line:sub(1, 1) == "@" then in_v = (line == "@V")
        elseif in_v then
            local n, _, ev = line:match("^(%d+)\t([^\t]*)\t(.*)$")
            n = tonumber(n)
            if n then
                if n > newest then newest = n end
                -- (friends 2's and 3's come as "@2 <text>": a start is the host's to say, and on a guest that is friend 1)
                local k, rest = ev:match("^@([23]) (.*)$")
                if k then ev = rest end
                local kind, field, stamp, anyway = coop8_lobby_parse_start(ev)
                if k then kind = nil end
                if kind then found[#found + 1] = { n = n, kind = kind, stamp = stamp, field = field, anyway = anyway }
                elseif ev:sub(1, 5) == "world" then world[#world + 1] = { n = n, text = ev, from = tonumber(k) }
                elseif ev:sub(1, 5) == "merc " then mercs[#mercs + 1] = { n = n, text = ev, from = tonumber(k) } end
            end
        end
    end
    return newest, found, world, mercs
end
coop8_lobby_parse_events = parse_events          -- (for the tests)
local function read_menu_events()
    local text = coop8_link_read()
    if not text or text == L.rx_text then return end
    L.rx_text = text
    local newest, found, world, mercs = parse_events(text)
    if newest < (L.rx_n or 0) then L.rx_n, L.joined_n = 0, 0 end      -- CoopNet restarted: its count starts again
    L.rx_newest = newest
    -- (not compared with coop8_ev_ack: stale after a plugin restart; a start handled in play is skipped by its stamp)
    for _, f in ipairs(found) do
        if f.n > (L.rx_n or 0) then on_lobbystart(f.kind, f.stamp, f.n, f.field, f.anyway) end
    end
    -- (a guest asking while our game loads is told so; our own answer comes here while we wait at the menu)
    for _, f in ipairs(world) do
        if f.n > (L.rx_n or 0) and coop8_hostworld_on_event then coop8_hostworld_on_event(f.text, f.from) end
    end
    local to_merc = L.auto_menu and L.auto_menu.kind == "merc" or L.deferred and L.deferred.kind == "merc"
    if to_merc or coop8_mercs_here and coop8_mercs_here() then      -- (at the mode's own menu, its stage loading, or on the way there)
        for _, f in ipairs(mercs) do
            if f.n > (L.rx_n or 0) then coop8_mercs_on_event(f.text, f.from) end
        end
    end
    L.rx_n = math.max(L.rx_n or 0, newest)
end
-- the guest's load (the game's own from there): done once in play. Still on the main menu with nothing loading 20 s
-- after, it didn't start (the game showed its own message, or the save couldn't be read). The loading screen and the
-- game's "press F" screen after it are a transition: waiting there is fine (a player may take a while).
local GUEST_STUCK, GUEST_FORGET = 20, 600
local function guest_step(now)
    local G = L.guest
    if L.world and coop8_session().state ~= "joined" then L.world = nil end      -- (left: the next join asks anew)
    if G and G.phase == "world" then                   -- waiting for the host's world: until we leave, or start on our own
        local mm = main_menu()
        local mgo = mm and safe(mm.call, mm, "get_GameObject")
        local gone = coop8_session().state ~= "joined" and "left the session" or in_play() and "in play"
            or not (mgo and safe(mgo.call, mgo, "get_DrawSelf") == true) and "the player started on their own" or nil
        if gone then
            L.guest = nil
            coop8_hostworld_cancel(gone)
        elseif now - (G.said or 0) > 6 or now < (G.said or 0) then
            G.said = now
            local pct, busy = coop8_hostworld_progress()
            if busy == "scene" then say("Waiting for " .. G.host .. ": they're in a cutscene")
            else say("Getting " .. G.host .. "'s world..." .. (pct and (" " .. pct .. "%") or "")) end
        end
        return
    end
    if not G or G.phase ~= "loading" then return end
    if in_play() then
        log("guest: into the game")
        L.guest = nil
        return
    end
    if now < G.t then G.t = now end
    local mm = main_menu()
    local mgo = mm and safe(mm.call, mm, "get_GameObject")
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    local at_menu = mgo ~= nil and safe(mgo.call, mgo, "get_DrawSelf") == true
    local moving = stm ~= nil and safe(stm.call, stm, "get_isRunningTransition") == true
    if at_menu and not moving and now - G.t > GUEST_STUCK then
        L.guest = nil
        if coop8_hostworld_disarm then coop8_hostworld_disarm("still at the main menu") end
        if coop8_coopsave_load_next then coop8_coopsave_load_next(nil) end
        if G.bare then say("Couldn't load " .. G.host .. "'s world" .. AGAIN())
        else say("Couldn't load your save: pick Continue to join " .. G.host) end
    elseif now - G.t > GUEST_FORGET then
        L.guest = nil
    end
end

-- Frame ---------------------------------------------------------------------------------------------------------
local tick_t = -100
local rx_t = -100
re.on_frame(function()
    if coop8_lobby_gen ~= GEN then return end
    local ok, err = pcall(function()
        local now = os.clock()
        pump_commands(now)
        guest_step(now)
        pcall(quick_step)
        pcall(code_step)
        local okp, errp = pcall(place_step, now)
        if not okp and errp ~= L.place_err then L.place_err = errp log("place error: " .. tostring(errp)) end
        if (now - rx_t >= 0.2 or now < rx_t) and not in_play() then
            rx_t = now
            local mm = main_menu()
            local mgo = mm and safe(mm.call, mm, "get_GameObject")
            if mgo and safe(mgo.call, mgo, "get_DrawSelf") == true then
                if not L.menu_since and coop8_rose_left then pcall(coop8_rose_left) end
                L.menu_since = L.menu_since or now
            else L.menu_since = nil end
            -- (the lobby, 2026-12-21) in a session, the main menu opens on the lobby: once per arrival at the menu and once
            -- per session (Back gives the game's list until then)
            local st0 = coop8_session().state
            local insess = (st0 == "hosting" or st0 == "joined") and type(coop8_session_fake) ~= "table"   -- (not a test's stand-in)
            local act = coop8_gamemenu_state and coop8_gamemenu_open and coop8_lobby_open_rule({ session = insess, menu_since = L.menu_since,
                now = now, opened = L.lobby_opened, page = coop8_gamemenu_state("main"), busy = L.deferred ~= nil or L.auto_menu ~= nil or L.guest ~= nil })
            if not insess then L.lobby_opened = nil
            elseif act == "mark" then L.lobby_opened = L.menu_since
            elseif act == "open" and not screen_over_menu() then          -- (not under the load screen or a question box)
                L.lobby_opened = L.menu_since
                coop8_gamemenu_open("main", coop8_lobby_root_page())
                log("the lobby opened (" .. st0 .. ")")
            end
            read_menu_events()
            if insess then dropin_step(now) end
            if L.deferred then pcall(deferred_step) end
            if L.auto_menu then pcall(auto_menu_step) end
        elseif in_play() then L.menu_since, L.deferred = nil, nil end
        if now - tick_t < 0.5 and now >= tick_t then return end
        tick_t = now
        if coop8_gamemenu_register then coop8_gamemenu_register("main", coop8_lobby_root_page) end
        if not in_play() then coop8_lobby_menu_save() end
        local st = coop8_session().state
        if st == "joined" and L.prev_state ~= "joined" then
            -- a start from before we joined is never acted on (RF5): the newest event there is now, not acted on
            local newest = parse_events(coop8_link_read() or "")
            L.joined_n = newest
            L.rx_n = math.max(L.rx_n or 0, newest)
            L.ready, L.dropin_tried = false, false
            local okj, errj = pcall(join_started, now)
            if not okj then log("join start error: " .. tostring(errj)) end
        end
        L.prev_state = st
        apply_roles()
        local playing = in_play() == true
        if playing ~= L.was_playing then L.was_playing = playing L.ready = L.keep_ready == true and not playing L.keep_ready = nil end    -- a game started, or back at the menu
        coop8_lobby_game_watch(playing)
        if now - (L.data_t or -100) >= 2 or now < (L.data_t or 0) then L.data_t = now pcall(host_data) pcall(me_step) end
    end)
    if not ok then log("frame error: " .. tostring(err)) end
end)
log("loaded (generation " .. GEN .. ")")
