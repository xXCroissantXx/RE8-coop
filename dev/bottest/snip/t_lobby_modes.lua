-- t_lobby_modes.lua (bot test, 2026-12-22): a lobby per game mode. The host's "What to play" - Story, Shadows of Rose, The
-- Mercenaries - changes the lobby's title, details, list and bodies for everybody. A stand-in session, unlocks and pages; the
-- only thing done for real is reading. At the main menu.
if not coop8_lobby_game_parse then return "FAIL coop8_lobby_game_parse missing" end
if coop8_in_play and coop8_in_play() then return "SKIP: not at the main menu" end
local bad, n = {}, 0
local function want(what, got, w)
    n = n + 1
    if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " (want " .. tostring(w) .. ")" end
end
local function text(x) if type(x) == "function" then return (x()) end return x end
local function labels(lines) local t = {} for _, l in ipairs(lines) do if not l.note then t[#t + 1] = text(l.label) end end return table.concat(t, ", ") end
local function line(lines, name) for _, l in ipairs(lines) do if text(l.label) == name then return l end end end
local function row(name) for _, r in ipairs(coop8_lobby_info().rows) do if r.label == name then return r.value end end return nil end
local L = coop8_lobby_data
local keep = { fake = coop8_session_fake, game = L.game, ready = coop8_lobby_ready(), owned = coop8_rose_owned, known = coop8_mercs_known_fake,
    open = coop8_gamemenu_open, back = coop8_gamemenu_back, start = coop8_mercs_start, menu = coop8_rose_open_menu, look = coop8_my_look,
    char = coop8_mercs.char, cmd = coop8_net_command, play = coop8_in_play, mmenu = coop8_mercs_menu }
local opened, backs, sent, started = {}, 0, {}, {}
local ok, err = pcall(function()
    -- the words
    local function P(t) local g = coop8_lobby_game_parse(t) return g.kind .. ":" .. tostring(g.stage) end
    want("parse story", P("story"), "story:nil") want("parse rose", P("rose"), "rose:nil") want("parse merc", P("merc 3"), "merc:3")
    want("parse merc, no stage", P("merc"), "merc:nil") want("parse merc, a stage there isn't", P("merc 99"), "merc:nil")
    want("parse nothing", P("-"), "story:nil") want("parse nil", P(nil), "story:nil") want("parse a newer version's word", P("arena 2"), "story:nil")
    want("text", coop8_lobby_game_text({ kind = "merc", stage = 5 }), "merc 5") want("text, no stage yet", coop8_lobby_game_text({ kind = "merc" }), "merc") want("text story", coop8_lobby_game_text({ kind = "story" }), "story")
    want("stage name", coop8_mercs_stage_name(0), "The Village") want("stage name", coop8_mercs_stage_name(11), "The Bloody River II")
    -- a host
    coop8_rose_owned = function() return true end
    coop8_gamemenu_open = function(menu, page) opened[#opened + 1] = page return true end
    coop8_gamemenu_back = function() backs = backs + 1 return true end
    coop8_net_command = function(t) sent[#sent + 1] = t end
    coop8_mercs_start = function(stage) started[#started + 1] = "merc " .. tostring(stage) return true end
    coop8_rose_open_menu = function() started[#started + 1] = "rose" return true end
    coop8_my_look = "heisenberg"
    coop8_mercs_known_fake = { chars = { true, true, false, false }, stages = { [0] = true, [2] = true } }
    coop8_mercs.char = nil
    local host_row = { id = "1", name = "Me", host = true, me = true, ready = false, diff = "Hardcore", look = "heisenberg" }
    local guest_row = { id = "2", name = "Friend", ready = true, look = "rose" }
    coop8_session_fake = { state = "hosting", type = "invite", lobby = "109775241000000001", owner = "1", owner_name = "Me",
        peer = "2", peer_name = "Friend", members = 2, max = 4, error = "-", members_list = { host_row, guest_row } }
    L.game = nil
    want("a session starts as the story", coop8_lobby_game().kind, "story")
    want("story: list", labels(coop8_lobby_session_lines("main")), "Start the game..., Your character, What to play, Invite a friend, Leave session")
    want("story: title", coop8_lobby_info().title, "Co-op lobby")
    want("story: our look", coop8_lobby_look(), "heisenberg")
    want("story: starts", labels(coop8_lobby_start_lines("main")):find("Mercenaries") == nil and labels(coop8_lobby_start_lines("main")):find("Rose") == nil, true)
    line(coop8_lobby_session_lines("main"), "What to play").run()
    local page = opened[#opened]
    want("what to play: page", page and page.title, "What to play")
    want("what to play: lines", labels(page.build()), "Story, Shadows of Rose, The Mercenaries, Back")
    want("what to play: picked", line(page.build(), "Story").value, "picked")
    line(page.build(), "The Mercenaries").run()
    want("back to the lobby after it", backs, 1)
    want("now the mode", coop8_lobby_game().kind .. coop8_lobby_game().stage, "merc0")
    -- The Mercenaries, the host
    want("merc: title", coop8_lobby_info().title, "The Mercenaries")
    want("merc: stage", row("Stage"), "The Village")
    want("merc: no difficulty, no chapter", tostring(row("Difficulty")) .. tostring(row("Chapter")), "nilnil")
    want("merc: players", row("Players"), "2/4")
    want("merc: list", labels(coop8_lobby_session_lines("main")), "Start the stage, Stage, Your character, What to play, Invite a friend, Leave session")
    want("merc: fits the list with Back", #coop8_lobby_session_lines("main") + 1 <= (coop8_gamemenu_lines_max and coop8_gamemenu_lines_max("main") or 7), true)
    want("merc: our look is the mode's character", coop8_lobby_look(), "ethan")
    want("the story's own pick stays", coop8_my_look, "heisenberg")
    line(coop8_lobby_session_lines("main"), "Stage").run()
    page = opened[#opened]
    want("stages: only the open ones", labels(page.build()), "The Village, The Factory, Back")
    line(page.build(), "The Factory").run()
    want("stage picked", row("Stage") .. " " .. coop8_lobby_game().stage, "The Factory 2")
    line(coop8_lobby_session_lines("main"), "Your character").run()
    page = opened[#opened]
    want("characters", labels(page.build()), "Ethan, Chris, Back")
    local locked = {} for _, l in ipairs(page.build()) do if l.note then locked[#locked + 1] = text(l.label) end end
    want("locked ones are shown, can't be picked", table.concat(locked, ", "), "Heisenberg (locked), Lady Dimitrescu (locked)")
    line(page.build(), "Chris").run()
    want("merc: Chris", coop8_mercs_char(), "chris") want("merc: Chris's body", coop8_lobby_look(), "chris_gear")
    want("a locked one can't be set", coop8_mercs_set_char("heisenberg"), false) want("still Chris", coop8_mercs_char(), "chris")
    line(coop8_lobby_session_lines("main"), "Start the stage").run()
    want("started, everybody ready", started[#started], "merc 2")
    guest_row.ready = false
    line(coop8_lobby_session_lines("main"), "Start the stage").run()
    want("a guest isn't ready: asked first", opened[#opened].title .. #started, "Not everyone is ready1")
    line(opened[#opened].build(), "Start anyway").run()
    want("start anyway", started[#started] .. #started, "merc 22")
    guest_row.ready = true
    -- a remembered pick that is locked now
    coop8_mercs.char = "dimitrescu" want("a pick that isn't open: the first one", coop8_mercs_char(), "ethan")
    coop8_mercs.char = "chris"
    -- unlocks not known yet: the game's own screens do it
    coop8_mercs_known_fake = false
    want("unknown: list", labels(coop8_lobby_session_lines("main")), "Start the stage, What to play, Invite a friend, Leave session")
    want("unknown: stage", row("Stage"), "You pick it at the start")
    line(coop8_lobby_session_lines("main"), "Start the stage").run()
    want("unknown: no stage given", started[#started], "merc nil")
    want("unknown: guests aren't told a stage", coop8_lobby_game_text(coop8_lobby_game()), "merc")
    coop8_mercs_known_fake = { chars = { true, true, true, true }, stages = { [0] = true } }
    want("a stage that isn't open any more: the first open one", coop8_lobby_game().stage, 0)
    want("Lady Dimitrescu can be picked when open", coop8_mercs_set_char("dimitrescu"), true) want("her body", coop8_lobby_look(), "dimitrescu")
    want("she has a body", coop8_look_by_key("dimitrescu").name, "Lady Dimitrescu")
    -- (the story's character list doesn't offer her)
    local story = coop8_look_pages(function() end, function() end).build()
    want("not in the story's list", line(story, "Lady Dimitrescu"), nil)
    -- the stage picked is kept through a look at the other modes
    coop8_mercs_known_fake = { chars = { true, true, true, true }, stages = { [0] = true, [2] = true } }
    coop8_lobby_set_game("merc", 2)
    for _, mode in ipairs({ "Story", "The Mercenaries" }) do
        line(coop8_lobby_session_lines("main"), "What to play").run() line(opened[#opened].build(), mode).run()
    end
    want("the stage is kept", coop8_lobby_game_text(coop8_lobby_game()), "merc 2")
    -- a start still waiting for the mode's menu (review 2026-12-22: it went off later, or said "Couldn't open" in the story)
    local M, real_play, real_menu, t = coop8_mercs, coop8_in_play, coop8_mercs_menu, os.clock()
    local function waiting() M.host = { stage = 2, char = "chris", t = t } end
    waiting() coop8_mercs_menu = function() return true end coop8_mercs_host_step(t + 0.1)
    want("its menu is up: still waiting", M.host ~= nil, true)
    coop8_mercs_menu = function() return false end coop8_mercs_host_step(t + 0.3) coop8_mercs_host_step(t + 0.5)
    want("gone for a moment: still waiting", M.host ~= nil, true)
    coop8_mercs_host_step(t + 3)
    want("backed out of its menu: no start any more", M.host, nil)
    waiting() coop8_in_play = function() return true end coop8_mercs_host_step(t + 0.1)
    want("in a game: no start any more", M.host, nil)
    coop8_in_play, coop8_mercs_menu = real_play, real_menu
    waiting() coop8_lobby_set_game("rose") want("another mode picked: no start any more", M.host, nil)
    waiting() coop8_lobby_set_game("merc", 0) want("another stage picked: no start any more", M.host, nil)
    M.host = nil
    -- what the host really started is what the session plays (their game's own Continue, another stage in the mode's menu)
    want("a start's words", table.concat({ coop8_lobby_started_game("continue", "-").kind, coop8_lobby_started_game("new", "-").kind, coop8_lobby_started_game("rose", "-").kind }, " "), "story story rose")
    want("a stage's start", coop8_lobby_game_text(coop8_lobby_started_game("merc", coop8_mercs_field(2))), "merc 2")
    coop8_lobby_set_game("merc", 2) L.started = { kind = "story" }
    coop8_lobby_game_watch(false) want("not in it yet: as picked", coop8_lobby_game().kind, "merc")
    coop8_lobby_game_watch(true) want("in the game: what it is", coop8_lobby_game().kind, "story") want("once", L.started, nil)
    -- Shadows of Rose
    coop8_lobby_set_game("rose")
    want("rose: title", coop8_lobby_info().title, "Shadows of Rose") want("rose: look", coop8_lobby_look(), "rose")
    want("rose: list", labels(coop8_lobby_session_lines("main")), "Start the game..., What to play, Invite a friend, Leave session")
    line(coop8_lobby_session_lines("main"), "Start the game...").run()
    want("rose: starts its menu", started[#started], "rose")
    -- everybody's body in her mode, whatever their own game says yet
    local w = coop8_stage_wanted(coop8_session(), true)
    want("rose: all bodies", w[1].look .. " " .. w[2].look, "rose rose")
    want("the session's rows aren't changed by it", host_row.look, "heisenberg")
    -- without the expansion
    coop8_rose_owned = function() return false end
    want("not owned: story", coop8_lobby_game().kind, "story")
    want("not owned: no What to play", labels(coop8_lobby_session_lines("main")), "Start the game..., Your character, Invite a friend, Leave session")
    want("not owned: can't be set", coop8_lobby_set_game("merc", 0), false)
    coop8_rose_owned = function() return true end
    -- the session's end takes the choice with it
    coop8_lobby_set_game("merc", 0)
    coop8_session_fake = { state = "none", type = "-", lobby = "-", owner = "-", owner_name = "-", peer = "-", members = 0, error = "-", members_list = {} }
    want("no session: story", coop8_lobby_game().kind, "story") want("no session: our look", coop8_lobby_look(), "heisenberg")
    -- a guest
    coop8_mercs_known_fake = { chars = { true, true, false, false }, stages = { [0] = true } }
    coop8_mercs.char = "chris"
    coop8_session_fake = { state = "joined", type = "invite", lobby = "109775241000000001", owner = "1", owner_name = "Host", game = "merc 7",
        peer = "1", members = 2, max = 4, error = "-", members_list = { { id = "1", name = "Host", host = true, look = "ethan", diff = "Casual" },
        { id = "2", name = "Me", me = true, ready = false, look = "chris_gear" } } }
    coop8_lobby_set_ready(false)
    want("guest: the host's game", coop8_lobby_game().kind .. coop8_lobby_game().stage, "merc7")
    want("guest: a stage they haven't open", row("Stage"), "The Castle II")
    want("guest: title", coop8_lobby_info().title, "The Mercenaries")
    want("guest: list", labels(coop8_lobby_session_lines("main")), "Ready, Your character, Leave session")
    want("guest: can't change it", coop8_lobby_set_game("rose"), false)
    want("guest: look", coop8_lobby_look(), "chris_gear")
    want("guest: card", coop8_lobby_info().card.head, "Not ready")
    -- their character: from the lobby only when they come from it; in the mode already, its own screen asks each time
    want("follow from the lobby: as picked", coop8_mercs_follow_char(false), "chris") want("follow from the mode: asked", coop8_mercs_follow_char(true), nil)
    -- Ready is for what the lobby plays: another mode takes it back, another stage doesn't
    coop8_lobby_game_watch(false) coop8_lobby_set_ready(true)
    coop8_session_fake.game = "merc 1" coop8_lobby_game_watch(false) want("another stage: still ready", coop8_lobby_ready(), true)
    coop8_session_fake.game = nil coop8_lobby_game_watch(false) want("the word not in for a moment: still ready", coop8_lobby_ready(), true)
    coop8_session_fake.game = "rose" coop8_lobby_game_watch(false) want("another mode: not ready", coop8_lobby_ready(), false)
    coop8_lobby_set_ready(true) coop8_lobby_game_watch(false) want("ready for that one", coop8_lobby_ready(), true)
    coop8_lobby_set_ready(false)
    coop8_rose_owned = function() return false end
    coop8_lobby_set_ready(true) want("no expansion: can't be ready for it", coop8_lobby_ready(), false)
    coop8_session_fake.game = "story" coop8_lobby_game_watch(false) coop8_lobby_set_ready(true) want("no expansion: ready for the story", coop8_lobby_ready(), true)
    coop8_lobby_set_ready(false)
    coop8_rose_owned = function() return true end
    coop8_session_fake.game = "merc" coop8_lobby_game_watch(false)
    want("guest: the host hasn't picked a stage", row("Stage"), "Host picks it at the start")
    coop8_mercs_known_fake = false
    want("guest, unknown: list", labels(coop8_lobby_session_lines("main")), "Ready, Leave session")
    want("guest, unknown: look", coop8_lobby_look(), "ethan")
    coop8_rose_owned = function() return false end
    want("guest without the expansion: told", coop8_lobby_info().card.sub, "You need the Winters' Expansion to join.")
    coop8_rose_owned = function() return true end
    coop8_session_fake.game = "rose"
    want("guest, rose: list", labels(coop8_lobby_session_lines("main")), "Ready, Leave session")
    coop8_session_fake.game = nil
    want("an older host: story", coop8_lobby_game().kind .. " " .. coop8_lobby_info().title, "story Co-op lobby")
end)
coop8_session_fake, L.game, coop8_rose_owned, coop8_mercs_known_fake = keep.fake, keep.game, keep.owned, keep.known
coop8_gamemenu_open, coop8_gamemenu_back, coop8_mercs_start, coop8_rose_open_menu, coop8_my_look = keep.open, keep.back, keep.start, keep.menu, keep.look
coop8_mercs.char, coop8_net_command, coop8_mercs.host, L.started, L.game_kind = keep.char, keep.cmd, nil, nil, nil
coop8_in_play, coop8_mercs_menu = keep.play, keep.mmenu
coop8_lobby_set_ready(keep.ready)
if not ok then bad[#bad + 1] = "error: " .. tostring(err) end
return (#bad == 0 and "PASS" or "FAIL " .. table.concat(bad, "; ")) .. " (" .. n .. " checks)"
