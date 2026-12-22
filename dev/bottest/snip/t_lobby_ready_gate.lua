-- t_lobby_ready_gate.lua (bot test, the co-op lobby plan Task 3): every start from the main menu while hosting waits for
-- the guests to be Ready, or for "Start anyway"; the start carries that choice, and a guest who isn't ready follows
-- only an "anyway" start.
--   coop8_lobby_wait_page(method)  coop8_lobby_parse_start(text)  coop8_lobby_start_allowed(ready, anyway)
--   coop8_lobby_follow_decision(kind, anyway)  coop8_gamemenu_start_gate (set by the lobby)
local wait_page, parse, allowed, decide = coop8_lobby_wait_page, coop8_lobby_parse_start, coop8_lobby_start_allowed, coop8_lobby_follow_decision
if not wait_page then return "FAIL coop8_lobby_wait_page missing" end
if not (parse and allowed and decide) then return "FAIL parse_start / start_allowed / follow_decision missing" end
local bad, n = {}, 0
local function want(what, got, w)
    n = n + 1
    if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " (want " .. tostring(w) .. ")" end
end
local function label(l) return type(l.label) == "function" and (l.label()) or l.label end
local saved, was_ready = coop8_session_fake, coop8_lobby_ready()
local host_row = { id = "1", name = "Me", host = true, me = true, ready = false }
local function hosting(friend_ready)
    coop8_session_fake = { state = "hosting", type = "invite", lobby = "109775241000000001", owner = "1", owner_name = "Me",
        peer = "2", members = 2, error = "-", members_list = { host_row, { id = "2", name = "Friend", host = false, me = false, ready = friend_ready } } }
end
hosting(false)
local p = wait_page("onNewGame")
want("wait page", p ~= nil, true)
if p then
    local lines = p.build and p.build() or p.lines or {}
    want("first line", lines[1] and label(lines[1]), "Waiting for Friend")
    local has_anyway, has_back = false, false
    for _, l in ipairs(lines) do
        if label(l) == "Start anyway" then
            has_anyway = true
            -- (final review 2026-12-21: it starts for everyone - a start that says "anyway" is followed by a guest who
            -- isn't ready too; the hint said they stay at the menu)
            want("Start anyway says what it does", type(l.hint) == "function" and (l.hint()) or l.hint, "Starts now for everyone, ready or not.")
        end
        if label(l) == "Back" then has_back = true end
    end
    want("Start anyway line", has_anyway, true)
    want("Back line", has_back, true)
end
want("gate set", type(coop8_gamemenu_start_gate), "function")
-- (at the menu a page; in play nothing: a load in play is never held)
local playing = coop8_in_play ~= nil and coop8_in_play() == true
if type(coop8_gamemenu_start_gate) == "function" then
    want(playing and "gate in play" or "gate page", coop8_gamemenu_start_gate("onContinue") ~= nil, not playing)
end
hosting(true)
want("all ready: no wait", wait_page("onNewGame"), nil)
coop8_session_fake = { state = "joined", members = 2, members_list = { host_row } }
want("guest: no wait", wait_page("onNewGame"), nil)
coop8_session_fake = { state = "none", members = 0, members_list = {} }
want("no session: no wait", wait_page("onContinue"), nil)
-- the start's text
local k, f, s, a = parse("lobbystart new d1948795948vt 1734800000001 0")
want("kind", k, "new") want("field", f, "d1948795948vt") want("stamp", s, "1734800000001") want("anyway 0", a, false)
k, f, s, a = parse("lobbystart continue - 1734800000002 1")
want("anyway 1", a, true) want("continue", k, "continue")
k, f, s, a = parse("lobbystart continue - 1734800000003")
want("older host: anyway", a, true) want("older host: stamp", s, "1734800000003")
want("not a start", parse("lobbystartx a b c"), nil)
want("allowed f f", allowed(false, false), false)
want("allowed f t", allowed(false, true), true)
want("allowed t f", allowed(true, false), true)
-- the guest: ready, then un-ready before the host's jump
coop8_session_fake = { state = "joined", members = 2, members_list = { host_row } }
coop8_lobby_set_ready(true)
want("ready follows", decide("continue", false), "follow")
coop8_lobby_set_ready(false)
want("un-ready at the jump", decide("new", false), "not ready")
want("anyway follows", decide("new", true), "follow")
coop8_lobby_set_ready(was_ready)
coop8_session_fake = saved
if #bad > 0 then return "FAIL " .. table.concat(bad, "; ") end
return "TRG PASS " .. n
