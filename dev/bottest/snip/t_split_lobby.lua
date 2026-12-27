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
local P1 = { id = "1", name = "Player 1", host = true, ready = false, look = "ethan" }
local P2 = { id = "2", name = "Player 2", ready = false, look = "chris" }
local function sess(type_, state, both, me)
    P1.me, P2.me = me == 1, me == 2
    local mine = state == "hosting" and { P1 } or {}
    return { state = state, type = type_, code = "-", lobby = "108086391056891905", owner = "1", owner_name = state == "joining" and "-" or "Player 1",
        peer = both and (me == 1 and "2" or "1") or "-", peer_name = both and (me == 1 and "Player 2" or "Player 1") or "-",
        members = both and 2 or #mine, max = 2, error = "-", chapter = "-", game = "story", members_list = both and { P1, P2 } or mine }
end
local keep = { fake = coop8_session_fake, on = coop8_split_on, ready = coop8_lobby_ready(), game = coop8_lobby_data.game, owned = coop8_rose_owned, check = coop8_check_session_line }
local ok, err = pcall(function()
    coop8_lobby_data.game = nil
    coop8_check_session_line = function() return nil end      -- (this game may really be linked: its own World check line comes and goes)
    coop8_rose_owned = function() return true end
    coop8_split_on = function() return true end
    coop8_session_fake = sess("local", "hosting", true, 1)
    for _, menu in ipairs({ "main", "pmenu", "pause" }) do none_of("player 1, " .. menu, coop8_lobby_session_lines(menu)) end
    want("player 1's list", labels(coop8_lobby_session_lines("main")), "|Start the game...|Your character|What to play|")
    want("the kind", coop8_lobby_info().rows[1].value, "Split screen")
    want("their friend's name", coop8_lobby_friend_name("2"), "Player 2")
    none_of("player 1's page", coop8_lobby_root_page().build())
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
    -- over Steam: as it was
    coop8_split_on = keep.on ~= nil and function() return false end or nil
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
coop8_session_fake, coop8_split_on, coop8_rose_owned, coop8_check_session_line = keep.fake, keep.on, keep.owned, keep.check
coop8_lobby_data.game = keep.game
if not ok then bad[#bad + 1] = "error: " .. tostring(err) end
return #bad == 0 and ("PASS split lobby pages, " .. n .. " checks") or ("FAIL " .. #bad .. "/" .. n .. ": " .. table.concat(bad, "; "))
