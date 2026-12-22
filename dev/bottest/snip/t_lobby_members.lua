-- t_lobby_members.lua (bot test, the co-op lobby plan Task 2): the session's members as coop8_lobby.lua reads them from
-- CoopNet's member lines, our own member data sent as "session me" lines, and the host's list of guests not ready.
--   coop8_lobby_members_parse(kv)  coop8_lobby_me_lines(state, last)  coop8_lobby_not_ready()
local parse, me_lines, not_ready = coop8_lobby_members_parse, coop8_lobby_me_lines, coop8_lobby_not_ready
if not parse then return "FAIL coop8_lobby_members_parse missing" end
if not (me_lines and not_ready) then return "FAIL coop8_lobby_me_lines / coop8_lobby_not_ready missing" end
local bad, n = {}, 0
local function want(what, got, w)
    n = n + 1
    if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " (want " .. tostring(w) .. ")" end
end
local T = "\t"
local rows = parse({ member1 = "111" .. T .. "Me" .. T .. "1" .. T .. "ethan" .. T .. "tps" .. T .. "1" .. T .. "Standard",
    member2 = "222" .. T .. "Friend" .. T .. "0" .. T .. "-" .. T .. "fps" .. T .. "0" .. T .. "-", self = "111" })
want("rows", #rows, 2)
if #rows == 2 then
    want("1 host", rows[1].host, true) want("1 me", rows[1].me, true) want("1 look", rows[1].look, "ethan")
    want("1 diff", rows[1].diff, "Standard") want("1 ready", rows[1].ready, true)
    want("2 host", rows[2].host, false) want("2 me", rows[2].me, false) want("2 look", rows[2].look, nil)
    want("2 view", rows[2].view, "fps") want("2 ready", rows[2].ready, false) want("2 name", rows[2].name, "Friend")
    want("2 id", rows[2].id, "222")
end
want("short row skipped", #parse({ member1 = "111" .. T .. "Me" .. T .. "1", self = "111" }), 0)
want("none", #parse({ self = "111" }), 0)
want("gap stops", #parse({ member1 = "1" .. T .. "A" .. T .. "1" .. T .. "-" .. T .. "-" .. T .. "-" .. T .. "-",
    member3 = "3" .. T .. "C" .. T .. "0" .. T .. "-" .. T .. "-" .. T .. "-" .. T .. "-", self = "1" }), 1)
-- our own member data: every key the first time, then only what changed
local st = { look = "rose", view = "tps", ready = false, diff = "-", ver = "0.5.19" }
local first = me_lines(st, nil)
want("first lines", #first, 5)
want("first look", first[1], "session me look rose")
want("first ready", first[3], "session me ready 0")
want("same again", #me_lines(st, st), 0)
local st2 = { look = "rose", view = "tps", ready = true, diff = "-", ver = "0.5.19" }
local ch = me_lines(st2, st)
want("ready changed", #ch, 1)
want("ready line", ch[1], "session me ready 1")
want("nil look", me_lines({ view = "fps" }, nil)[1], "session me look -")
-- the host's list of guests not ready
local saved = coop8_session_fake
local host_row = { id = "1", name = "Me", host = true, me = true, ready = false }
coop8_session_fake = { state = "hosting", members = 2, members_list = { host_row, { id = "2", name = "Friend", host = false, me = false, ready = false } } }
local nr = not_ready()
want("not ready count", #nr, 1)
want("not ready name", nr[1], "Friend")
coop8_session_fake = { state = "hosting", members = 2, members_list = { host_row, { id = "2", name = "Friend", host = false, me = false, ready = true } } }
want("all ready", #not_ready(), 0)
coop8_session_fake = { state = "joined", members = 2, members_list = { host_row, { id = "2", name = "Friend", ready = false } } }
want("as a guest", #not_ready(), 0)
coop8_session_fake = saved
-- our own ready
if coop8_lobby_set_ready and coop8_lobby_ready then
    local was = coop8_lobby_ready()
    coop8_lobby_set_ready(true) want("set ready", coop8_lobby_ready(), true)
    coop8_lobby_set_ready(false) want("set not ready", coop8_lobby_ready(), false)
    coop8_lobby_set_ready(was)
else
    bad[#bad + 1] = "coop8_lobby_set_ready / coop8_lobby_ready missing"
end
if #bad > 0 then return "FAIL " .. table.concat(bad, "; ") end
return "TLM PASS " .. n
