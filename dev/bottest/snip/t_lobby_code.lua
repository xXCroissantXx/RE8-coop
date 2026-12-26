-- t_lobby_code.lua (bot test, any place): a session with a code. The host picks "With a code" and everyone in the lobby reads it; whoever has
-- it types its four digits (or steps through them with the pad) and joins that session; a wrong one, a full one and two with the same say so.
local P = coop8_lobby_pages
local bad, n, asked = {}, 0, {}
local function want(what, got, w) n = n + 1 if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " (want " .. tostring(w) .. ")" end end
if not P.code then return "FAIL no code page" end
local sn, ss, sf = coop8_net_command, coop8_session_fake, coop8_sessions_fake
local function val(l) local v = l.value if type(v) == "function" then v = v() end return v end
local function line(page, label) for _, l in ipairs(page.build()) do if l.label == label then return l end end end
local ok, err = pcall(function()
    coop8_net_command = function(t) asked[#asked + 1] = t end
    coop8_session_fake = { state = "none", type = "-", lobby = "-", owner = "-", owner_name = "-", peer = "-", members = 0, error = "-", members_list = {} }
    coop8_sessions_fake = { state = "none", raw = 0, list = {} }
    local h = line(P.host("main"), "With a code")
    want("host page has it", h ~= nil, true)
    if h then h.run() want("asks for one", asked[#asked], "session host code") end
    want("search page leads there", line(P.find("main", 7), "Join with a code") ~= nil, true)
    for _, m in ipairs({ { "main", 7 }, { "pmenu", 6 }, { "f9", 7 } }) do
        local pg = P.code(m[1], m[2])
        pg.on_show()
        local ls = pg.build()
        want(m[1] .. ": fits", #ls <= m[2], true) want(m[1] .. ": Back last", ls[#ls].label, "Back")
        want(m[1] .. ": empty", val(ls[1]), "_ _ _ _")
        asked = {}
        ls[1].run() want(m[1] .. ": nothing asked without all four", #asked, 0)
        for _, d in ipairs({ 4, 8, 2, 1 }) do coop8_lobby_code_digit(d) end
        want(m[1] .. ": typed", val(pg.build()[1]), "4 8 2 1")
        coop8_lobby_code_digit(7) want(m[1] .. ": a fifth starts anew", val(pg.build()[1]), "7 _ _ _")
        -- the pad: a press on a digit's line steps it
        pg.on_show()
        line(pg, "First digit").run() want(m[1] .. ": the first starts at 1", val(line(pg, "First digit")), "1")
        for _ = 1, 9 do line(pg, "First digit").run() end want(m[1] .. ": and never is 0", val(line(pg, "First digit")), "1")
        for _, w in ipairs({ "Second", "Third", "Fourth" }) do line(pg, w .. " digit").run() end
        want(m[1] .. ": stepped", val(pg.build()[1]), "1 0 0 0")
        asked = {}
        pg.build()[1].run() want(m[1] .. ": looked for", asked[1], "session find 1000")
    end
    -- what the search says
    local function answer(list, state) coop8_sessions_fake = { state = state or "done", raw = #list, list = list } return coop8_lobby_code_found("1000") end
    local function row(id, members, kind) return { lobby = id, kind = kind or "code", host_id = "9", members = members, mode = "tps", chapter = "Chapter 1", host_name = "Alex" } end
    want("searching", (answer({}, "searching")), "wait") want("Steam says no", (answer({}, "failed")), "failed") want("none", (answer({})), "none")
    want("one", (answer({ row("5", "1/4") })), "join") want("which", select(2, answer({ row("5", "1/4") })).lobby, "5")
    want("full", (answer({ row("5", "4/4") })), "full") want("an old plain search's", (answer({ row("5", "1/4", "public") })), "none")
    want("two", (answer({ row("5", "1/4"), row("6", "1/4") })), "pick")
    -- everybody in the lobby reads it
    for _, st in ipairs({ "hosting", "joined" }) do
        coop8_session_fake = { state = st, type = "code", code = "4821", lobby = "5", owner = "9", owner_name = "Alex", peer = "-", members = 1, max = 4, error = "-", chapter = "-", game = "story", members_list = {} }
        local v for _, r in ipairs(coop8_lobby_info().rows) do if r.label == "Code" then v = r.value end end
        want(st .. ": the lobby shows it", v, "4821")
    end
    coop8_session_fake.type, coop8_session_fake.code = "public", "-"
    for _, r in ipairs(coop8_lobby_info().rows) do if r.label == "Code" then want("none otherwise", r.value, nil) end end
end)
coop8_net_command, coop8_session_fake, coop8_sessions_fake = sn, ss, sf
if not ok then bad[#bad + 1] = "error: " .. tostring(err) end
return (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (bad[1] and ": " .. table.concat(bad, "; ") or "")
