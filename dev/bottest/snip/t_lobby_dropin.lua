-- t_lobby_dropin.lua (bot test, full review 2026-12-21), pure rules of the co-op lobby:
--   coop8_lobby_dropin(st)     a guest who picks Ready while the host already plays goes in (they were stranded: the
--                              host's start is said once, and one who wasn't ready then had no way in but to leave)
--   coop8_lobby_open_rule(st)  the main menu opens on the lobby once per arrival, and Back stays back
--   coop8_lobby_start_texts(kind, field, stamp, anyway)  what a start sends: the line of now and, for a friend on
--                              v0.5.19 or older, the line they know (they ignored the new one)
--   coop8_lobby_session_text(last, text, missed)  a session file that couldn't be read isn't "no session"
-- and the guest's lobby screen says the host plays.
for _, n in ipairs({ "dropin", "open_rule", "start_texts", "session_text" }) do
    if not _G["coop8_lobby_" .. n] then return "FAIL coop8_lobby_" .. n .. " missing" end
end
local bad, n = {}, 0
local function want(what, got, w)
    n = n + 1
    if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " (want " .. tostring(w) .. ")" end
end
local function with(t, o) local r = {} for k, v in pairs(t) do r[k] = v end for k, v in pairs(o) do r[k] = v end return r end
local G = { state = "joined", menu = true, ready = true, chapter = "Chapter 2-1", busy = false, tried = false }
want("ready, the host plays", coop8_lobby_dropin(G), true)
want("not ready", coop8_lobby_dropin(with(G, { ready = false })), false)
want("the host is at the menu", coop8_lobby_dropin(with(G, { chapter = "-" })), false)
want("no chapter known", coop8_lobby_dropin(with(G, { chapter = "" })), false)
want("already following", coop8_lobby_dropin(with(G, { busy = true })), false)
want("tried with this Ready", coop8_lobby_dropin(with(G, { tried = true })), false)
want("not at the menu", coop8_lobby_dropin(with(G, { menu = false })), false)
want("the host itself", coop8_lobby_dropin(with(G, { state = "hosting" })), false)

local O = { session = true, menu_since = 10, now = 11, opened = nil, page = "game", busy = false }
want("arrived at the menu", coop8_lobby_open_rule(O), "open")
want("too early", coop8_lobby_open_rule(with(O, { now = 10.2 })), nil)
want("opened already (Back)", coop8_lobby_open_rule(with(O, { opened = 10 })), nil)
want("a page is up (hosted from it): that counts", coop8_lobby_open_rule(with(O, { page = "page" })), "mark")
want("a new arrival", coop8_lobby_open_rule(with(O, { opened = 3 })), "open")
want("no session", coop8_lobby_open_rule(with(O, { session = false })), nil)
want("a start is on its way", coop8_lobby_open_rule(with(O, { busy = true })), nil)
local r = with(O, {}) r.menu_since = nil
want("not at the menu: no lobby", coop8_lobby_open_rule(r), nil)

local t = coop8_lobby_start_texts("new", "d1v", "1734800000001", false)
want("lines sent", #t, 2)
want("now's line", t[1], "lobbystart new d1v 1734800000001 0")
want("the older one, same stamp", t[2], "lobbystart new d1v 1734800000001")
want("anyway", coop8_lobby_start_texts("continue", "-", "5", true)[1], "lobbystart continue - 5 1")

local last = { state = "hosting" }
want("read", coop8_lobby_session_text(last, "state=joined\nowner=1\n", 0), "new")
want("no file for a moment", coop8_lobby_session_text(last, nil, 0), "keep")
want("half a file", coop8_lobby_session_text(last, "owner=1\n", 3), "keep")
want("gone for good", coop8_lobby_session_text(last, nil, 10), "new")
want("nothing known before", coop8_lobby_session_text(nil, nil, 0), "new")

-- the guest's screen
local saved, was = coop8_session_fake, coop8_lobby_ready()
coop8_session_fake = { state = "joined", type = "invite", lobby = "1", owner = "1", owner_name = "Pal", peer = "1", members = 2, error = "-",
    chapter = "Chapter 2-1", members_list = { { id = "1", name = "Pal", host = true }, { id = "2", name = "Me", me = true } } }
coop8_lobby_set_ready(false)
local i = coop8_lobby_info()
want("card", i.card.head, "Pal is playing")
want("card's text", i.card.sub, "Pick Ready to join them now.")
local ch
for _, row in ipairs(i.rows) do if row.label == "Chapter" then ch = row.value end end
want("chapter shown", ch, "Chapter 2-1")
coop8_session_fake.chapter = "-"
want("card, at the menu", coop8_lobby_info().card.head, "Not ready")
coop8_session_fake = saved
coop8_lobby_set_ready(was)
if #bad > 0 then return "FAIL " .. table.concat(bad, "; ") end
return "TLD PASS " .. n
