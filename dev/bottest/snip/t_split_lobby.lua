-- t_split_lobby.lua (bot test, 2026-12-26): the co-op pages in split screen. The session is simply there while both games run:
-- nobody hosts, joins, invites or leaves. With a Steam session every one of those lines is there as before. A stand-in session.
local bad, n = {}, 0
local function want(what, got, w)
    n = n + 1
    if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " (want " .. tostring(w) .. ")" end
end
local function text(x) if type(x) == "function" then return (x()) end return x end
local function labels(lines) local t = {} for _, l in ipairs(lines) do t[#t + 1] = text(l.label) end return "|" .. table.concat(t, "|") .. "|" end
local NOT = { "Leave session", "Leave co-op", "Invite a friend", "Quick join", "Search sessions", "Host a session", "Invites", "Join a friend", "Cancel" }
local function none_of(what, lines)
    local l = labels(lines)
    for _, name in ipairs(NOT) do want(what .. ": " .. name, l:find("|" .. name .. "|", 1, true) == nil, true) end
    return l
end
local ONE, TWO = "76561198000000001", "76561202294967297"      -- (one Steam account: player 2 has its number + 2^32)
local P1 = { id = ONE, name = "Player 1", host = true, ready = false, look = "ethan" }
local P2 = { id = TWO, name = "Player 2", ready = false, look = "chris" }
local function sess(type_, state, both, me)
    P1.me, P2.me = me == 1, me == 2
    local mine = state == "hosting" and { P1 } or {}
    return { state = state, type = type_, code = "-", lobby = "108086391056891905", owner = ONE, self = me == 1 and ONE or TWO, owner_name = state == "joining" and "-" or "Player 1",
        peer = both and (me == 1 and TWO or ONE) or "-", peer_name = both and (me == 1 and "Player 2" or "Player 1") or "-",
        members = both and 2 or #mine, max = 2, error = "-", chapter = "-", game = "story", members_list = both and { P1, P2 } or mine }
end
local keep = { fake = coop8_session_fake, on = coop8_split_linked, phase = coop8_split_phase, can = coop8_split_ready, helper = coop8_split_helper, add = coop8_split_add, again = coop8_split_again, remove = coop8_split_remove, pick = coop8_split_pick, may = coop8_split_can_pick, look = coop8_split_look, choice = coop8_menu_split, play = coop8_in_play, player = coop8_split_player, ready = coop8_lobby_ready(), game = coop8_lobby_data.game, owned = coop8_rose_owned, check = coop8_check_session_line }
local ok, err = pcall(function()
    coop8_lobby_data.game = nil
    coop8_check_session_line = function() return nil end      -- (this game may really be linked: its own World check line comes and goes)
    coop8_rose_owned = function() return true end
    coop8_split_linked = function() return true end
    coop8_split_ready = function() return true end
    local phase, msg = "on", nil
    coop8_split_phase = function() return phase, msg end
    coop8_split_player = function() return coop8_session_fake.self == ONE and 1 or 2 end
    coop8_session_fake = sess("local", "hosting", true, 1)
    for _, menu in ipairs({ "main", "pmenu", "pause" }) do none_of("player 1, " .. menu, coop8_lobby_session_lines(menu)) end
    want("player 1's list", labels(coop8_lobby_session_lines("main")), "|Start the game...|Your character|What to play|Remove player 2|")
    want("the kind", coop8_lobby_info().rows[1].value, "Split screen")
    want("their friend's name", coop8_lobby_friend_name(TWO), "Player 2")
    want("their own", coop8_lobby_friend_name(ONE), "Player 1")
    none_of("player 1's page", coop8_lobby_root_page().build())
    -- player 2 picks their character on the whole screen (their own lobby isn't seen)
    local picks, can = 0, coop8_split_can_pick
    coop8_split_can_pick, coop8_split_pick = function() return true end, function() picks = picks + 1 end
    want("with player 2's character", labels(coop8_lobby_session_lines("main")), "|Start the game...|Your character|What to play|Player 2's character|Remove player 2|")
    for _, l in ipairs(coop8_lobby_session_lines("main")) do if text(l.label) == "Player 2's character" then l.run() end end want("their lobby is asked for", picks, 1)
    want("not in play", labels(coop8_lobby_session_lines("pmenu")):find("Player 2's", 1, true), nil)
    local was = coop8_lobby_data.game coop8_lobby_data.game = { kind = "merc", stage = 0, lobby = coop8_session_fake.lobby }
    want("The Mercenaries: seven lines at most", #coop8_lobby_root_page().build() <= 7, true) coop8_lobby_data.game = was coop8_split_can_pick = can
    none_of("player 1's pause page", coop8_menu_pause_page().build())
    local f9 = {} for _, it in ipairs(coop8_menu_items_now()) do f9[#f9 + 1] = it end
    none_of("player 1's F9 page", f9)
    want("F9 closes", f9[#f9] and f9[#f9].label, "Close")
    coop8_session_fake = sess("local", "hosting", false, 1)
    none_of("player 1 alone", coop8_lobby_session_lines("main"))
    want("player 2 isn't there", coop8_lobby_info().card.head, "Waiting for player 2")
    want("nobody to invite", coop8_lobby_info().card.sub:find("nvite") == nil, true)
    coop8_session_fake = sess("local", "joined", true, 2)
    for _, menu in ipairs({ "main", "pmenu", "pause" }) do none_of("player 2, " .. menu, coop8_lobby_session_lines(menu)) end
    want("player 2's friend's name", coop8_lobby_friend_name(ONE), "Player 1")
    want("player 2's list", labels(coop8_lobby_session_lines("main")), "|Ready|Your character|")
    none_of("player 2's pause page", coop8_menu_pause_page().build())
    -- linked and in a level, the World check's line is there in split screen too
    coop8_check_session_line = function() return "World check: in step" end
    want("player 2's list, in a level", labels(coop8_lobby_session_lines("main")), "|Ready|Your character|World check: in step|")
    coop8_check_session_line = function() return nil end
    coop8_session_fake = sess("local", "joining", false, 2)
    for _, menu in ipairs({ "main", "pmenu" }) do
        local l = none_of("player 2 alone, " .. menu, coop8_lobby_session_lines(menu))
        want("player 2 waits, " .. menu, l:find("|Waiting for player 1|", 1, true) ~= nil, true)
    end
    -- (CoopNet not started yet: no session at all)
    coop8_session_fake = sess("-", "none", false, 2)
    none_of("before the plugin", coop8_lobby_root_page().build())
    -- player 2's own game has none of it
    coop8_split_ready = function() return false end
    coop8_session_fake = sess("local", "joined", true, 2)
    for _, menu in ipairs({ "main", "pmenu", "pause" }) do want("player 2 removes nobody, " .. menu, labels(coop8_lobby_session_lines(menu)):find("layer 2") == nil, true) end
    coop8_split_ready = function() return true end
    -- player 1's lines while adding, playing, lost
    local opened, did = {}, {}
    local function line(lines, name) for _, l in ipairs(lines) do if text(l.label) == name then return l end end end
    coop8_split_remove, coop8_split_again = function() did[#did + 1] = "remove" end, function() did[#did + 1] = "again" return true end
    coop8_session_fake = sess("local", "hosting", false, 1) phase, msg = "starting", "Making player 2's copy of the game..."
    want("starting: what it does", coop8_lobby_info().card.sub, msg)
    want("starting: can be stopped", line(coop8_lobby_session_lines("main"), "Remove player 2") ~= nil, true)
    phase, msg = "lost", "Player 2's game has closed."
    want("lost", labels(coop8_lobby_session_lines("main")), "|Start the game...|Your character|What to play|Bring player 2 back|Remove player 2|")
    want("lost: said", coop8_lobby_info().card.sub, msg)
    -- (the link takes some seconds to let player 2 go: they are still in the list then)
    coop8_session_fake = sess("local", "hosting", true, 1) want("lost, still listed: said at once", coop8_lobby_info().card.head, "Player 2 is gone")
    phase, msg = "starting", "It's opening. This takes about 40 seconds." want("coming back, still listed", coop8_lobby_info().card.sub, msg)
    coop8_session_fake = sess("local", "hosting", false, 1) phase, msg = "lost", "Player 2's game has closed."
    want("lost, the page", #coop8_lobby_root_page().build() <= 7, true)
    for _, menu in ipairs({ "pmenu", "pause" }) do
        phase = "lost" local l = coop8_lobby_session_lines(menu)
        want("in play, lost: " .. menu, line(l, "Bring player 2 back") ~= nil and line(l, "Remove player 2") ~= nil, true) want("six rows with Back, " .. menu, #l <= (menu == "pmenu" and 5 or 6), true)
        phase = "on" l = coop8_lobby_session_lines(menu) want("in play, on: " .. menu, line(l, "Bring player 2 back") == nil and line(l, "Remove player 2") ~= nil, true)
    end
    phase = "lost" line(coop8_lobby_session_lines("main"), "Bring player 2 back").run() want("brought back", did[#did], "again")
    local ask = coop8_split_remove_page("main").build() want("asked first", labels(ask), "|Yes, remove player 2|Back|") ask[1].run() want("removed", did[#did], "remove")
    local g = coop8_lobby_data.game
    coop8_lobby_data.game = { kind = "merc", stage = 0, lobby = coop8_session_fake.lobby } want("The Mercenaries it is", coop8_lobby_game().kind, "merc") want("The Mercenaries, lost: seven lines at most", #coop8_lobby_root_page().build() <= 7, true) coop8_lobby_data.game = g
    -- adding: the host alone in a Steam session
    coop8_split_linked = function() return false end
    phase, msg = "off", nil
    local ADD = "Add a player on this PC"
    coop8_session_fake = sess("friends", "hosting", false, 1)
    want("host alone", labels(coop8_lobby_session_lines("main")), "|Start the game...|Your character|What to play|Invite a friend|" .. ADD .. "|Leave session|")
    want("host alone, seven lines", #coop8_lobby_root_page().build(), 7)
    want("not in play", labels(coop8_lobby_session_lines("pmenu")):find(ADD, 1, true), nil)
    phase, msg = "failed", "Steam isn't running." want("failed: said", coop8_lobby_info().card.sub, msg) phase, msg = "off", nil
    coop8_session_fake = sess("friends", "hosting", true, 1)
    want("a friend there: why not", line(coop8_lobby_session_lines("main"), ADD).hint, "Not while friends online are in the session.")
    want("can it", coop8_split_can_add(coop8_session_fake), false)
    coop8_session_fake = sess("friends", "joined", true, 2) want("a guest can't", labels(coop8_lobby_session_lines("main")):find(ADD, 1, true), nil)
    coop8_session_fake = sess("-", "none", false, 1) want("Host a session", labels(coop8_lobby_pages.host("main").build()), "|Public|Friends only|Invite only|With a code|Split screen|Back|")
    coop8_split_ready = function() return false end
    want("no helper: no Split screen", labels(coop8_lobby_pages.host("main").build()), "|Public|Friends only|Invite only|With a code|Back|")
    coop8_session_fake = sess("friends", "hosting", false, 1) want("no helper: no line", labels(coop8_lobby_session_lines("main")):find(ADD, 1, true), nil)
    coop8_split_ready = function() return true end
    want("Invite, Story", labels(coop8_lobby_pages.invite_friend("main", 7).build()):find(ADD, 1, true), nil)
    if coop8_mercs_known() then
        coop8_lobby_data.game = { kind = "merc", stage = 0, lobby = coop8_session_fake.lobby }
        want("The Mercenaries: not in the lobby's lines", labels(coop8_lobby_session_lines("main")):find(ADD, 1, true), nil)
        want("but first on the Invite page", text(coop8_lobby_pages.invite_friend("main", 7).build()[1].label), ADD) coop8_lobby_data.game = g
    end
    -- what was picked to play goes along into split screen's session, and back
    if coop8_lobby_carry then
        local function sit(lobby, type_, state) return { state = state or "hosting", lobby = lobby, type = type_ } end
        local pick = { kind = "merc", stage = 1, lobby = "A" }
        local last = coop8_lobby_carry(pick, nil, sit("A", "friends")) last = coop8_lobby_carry(pick, last, sit("B", "local")) want("the pick goes along", pick.lobby, "B")
        last = coop8_lobby_carry(pick, last, sit("-", "-", "creating")) last = coop8_lobby_carry(pick, last, sit("C", "friends")) want("and back", pick.lobby, "C")
        last = coop8_lobby_carry(pick, last, sit("D", "friends")) want("another Steam session begins anew", pick.lobby, "C")
        want("nothing picked", type(coop8_lobby_carry(nil, last, sit("E", "local"))), "table")
    else bad[#bad + 1] = "no coop8_lobby_carry" end
    -- the page
    local choices, room, monitors, added = { one = "keyboard", two = "pad", screen = "stacked", fps = 60, light = false }, 30, 1, nil
    coop8_menu_split = function(c) if c then choices = c end return choices end
    coop8_split_helper = function() return { monitors = monitors, room = room } end
    coop8_split_add = function(c) added = c return true end
    coop8_split_look = function() did[#did + 1] = "look" end
    local page = coop8_split_page("main")
    local function row(name) return line(page.build(), name) end
    want("the page", labels(page.build()), "|Player 1|Player 2|Screen|Frame rate|Graphics|Add player 2|Back|") want("it looks", did[#did], "look")
    want("player 1", text(row("Player 1").value), "Keyboard and mouse") want("player 2", text(row("Player 2").value), "Controller")
    row("Player 2").run() want("player 2 on the keyboard", text(row("Player 2").value), "Keyboard and mouse") want("so player 1 isn't", text(row("Player 1").value), "Controller")
    want("screen", text(row("Screen").value), "Top and bottom") row("Screen").run() want("side", text(row("Screen").value), "Side by side") row("Screen").run() want("one monitor", text(row("Screen").value), "Top and bottom")
    monitors = 2 row("Screen").run() row("Screen").run() want("two monitors", text(row("Screen").value), "One monitor each")
    row("Frame rate").run() want("frame rate", text(row("Frame rate").value), "90") row("Graphics").run() want("graphics", text(row("Graphics").value), "Lighter for both")
    want("memory enough", row("Add player 2").hint:find("GB") == nil, true) room = 7 want("memory short", row("Add player 2").hint:find("7 GB") ~= nil, true)
    row("Add player 2").run() want("added with these", added and table.concat({ added.inputs[1], added.inputs[2], added.screen, added.fps, tostring(added.light) }, " "), "pad keyboard monitors 90 true")
    -- over Steam: as it was
    coop8_split_ready = function() return false end
    coop8_split_player = keep.player
    coop8_split_linked = function() return false end
    coop8_session_fake = sess("friends", "hosting", true, 1)
    want("Steam, host", labels(coop8_lobby_session_lines("main")), "|Start the game...|Your character|What to play|Invite a friend|Leave session|")
    want("Steam, the kind", coop8_lobby_info().rows[1].value, "Friends only")
    want("Steam, pause menu", labels(coop8_menu_pause_page().build()):find("|Leave co-op|", 1, true) ~= nil, true)
    coop8_session_fake = sess("friends", "joined", true, 2)
    want("Steam, guest", labels(coop8_lobby_session_lines("main")), "|Ready|Your character|Leave session|")
    coop8_session_fake = sess("-", "none", false, 1)
    local l = labels(coop8_lobby_root_page().build())
    for _, name in ipairs({ "Quick join", "Search sessions", "Host a session", "Invites", "Join a friend" }) do want("Steam, no session: " .. name, l:find("|" .. name .. "|", 1, true) ~= nil, true) end
end)
coop8_split_phase, coop8_split_ready, coop8_split_helper, coop8_split_add, coop8_split_again, coop8_split_remove, coop8_split_look, coop8_menu_split, coop8_in_play = keep.phase, keep.can, keep.helper, keep.add, keep.again, keep.remove, keep.look, keep.choice, keep.play
coop8_split_pick, coop8_split_can_pick = keep.pick, keep.may
coop8_session_fake, coop8_split_linked, coop8_split_player, coop8_rose_owned, coop8_check_session_line = keep.fake, keep.on, keep.player, keep.owned, keep.check
coop8_lobby_data.game = keep.game
if not ok then bad[#bad + 1] = "error: " .. tostring(err) end
return #bad == 0 and ("PASS split lobby pages, " .. n .. " checks") or ("FAIL " .. #bad .. "/" .. n .. ": " .. table.concat(bad, "; "))
