-- t_hostworld_join.lua (dev test, instant; one bot in play with the other one linked): where "the host's world" meets the
-- join, the lobby and the menus (2026-12-15).
--   * a guest or a joiner (behind or ahead of the host too) has "Load the host's world" on F9 and the Session page, which
--     asks first; a host or a game without roles hasn't; the Session page keeps to the pause list's rows;
--   * a joiner may send "worldask" (its world stays held back);
--   * back in play in the host's world, a guest or a joiner joins again from the start; a host doesn't;
--   * at the main menu the lobby hands the world's events on, once each;
--   * the F9 setting "Joining": the host's world, or my own save.
local J, W, L = coop8_join_state, coop8_hostworld, coop8_lobby
if not (J and W and coop8_join_after_world and coop8_lobby_parse_events and coop8_hostworld_line and coop8_menu_joining_item) then
    return "FAIL coop8_join_after_world / coop8_lobby_parse_events / coop8_hostworld_line / coop8_menu_joining_item missing"
end
local keep = {}
for _, k in ipairs({ "role", "phase", "t", "host_chapter", "host_flows", "rounds", "ask_t", "msg", "msg_t", "msg_force" }) do keep[k] = J[k] end
local real_send, real_ask, real_world = coop8_send_event, coop8_hostworld_ask, coop8_join_world
local sent, asked, bad = {}, 0, {}
coop8_send_event = function(t) sent[#sent + 1] = t return true end
coop8_hostworld_ask = function() asked = asked + 1 return true end
local function labels(lines)
    local out = {}
    for _, l in ipairs(lines or {}) do out[#out + 1] = tostring((type(l.label) == "function" and l.label()) or l.label) end
    return out
end
local function has(list) for _, t in ipairs(list) do if t == "Load the host's world" then return true end end return false end
local function want(what, got, w) if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) end end
local ok, err = pcall(function()
    if not coop8_friend_pos(os.clock()) then error("SKIP: the other bot isn't linked", 0) end
    for _, c in ipairs({ { "guest", nil, true }, { "joiner", "behind", true }, { "joiner", "ahead", true }, { "host", nil, false }, { nil, nil, false } }) do
        J.role, J.phase = c[1], c[2]
        local who = tostring(c[1]) .. (c[2] and " " .. c[2] or "")
        want("F9 of a " .. who, has(labels(coop8_menu_items_now())), c[3])
        local ses = labels(coop8_lobby_session_lines("pmenu"))
        want("Session page of a " .. who, has(ses), c[3])
        if #ses > 5 then bad[#bad + 1] = "Session page of a " .. who .. ": " .. #ses .. " lines (5 + Back at most)" end
    end
    -- the line asks first
    J.role, J.phase, J.host_chapter = "guest", nil, nil          -- (the bots may be in different stories)
    local page, backs
    local line = coop8_hostworld_line(function(p) page = p end, function() backs = (backs or 0) + 1 end)
    line.run()
    local q = page and page.build() or {}
    want("the question", table.concat(labels(q), "/"), "Yes, load it/No")
    q[2].run()
    want("No asks nothing", asked, 0)
    q[1].run()
    want("Yes asks", asked, 1)
    want("both close the question", backs, 2)
    -- a joiner's world talk
    J.role = "joiner"
    want("a joiner may ask", coop8_join_allows("worldask 5 1"), true)
    want("a joiner's doors stay", coop8_join_allows("door x 1"), false)
    -- joining again
    local now = os.clock()
    for _, c in ipairs({ { "guest", nil }, { "joiner", "ahead" }, { "joiner", "behind" } }) do
        J.role, J.phase, J.host_chapter, sent = c[1], c[2], "Chapter9", {}
        want("after the load, " .. c[1], coop8_join_after_world(now), true)
        want("  it joins", J.role .. " " .. tostring(J.phase) .. " " .. tostring(J.host_chapter), "joiner wait_chapter nil")
        want("  and asks for everything", table.concat(sent, ","), "joinsync")
    end
    for _, r in ipairs({ "host", "none" }) do
        J.role, J.phase, sent = r ~= "none" and r or nil, nil, {}
        want("after the load, " .. r, coop8_join_after_world(now), false)
        want("  nothing sent", #sent, 0)
    end
    -- the lobby's reading at the menu
    local text = "@V\n1\t-\tlobbystart continue - 77\n2\t-\tworldask 900001 1\n3\t-\tdoor x\n4\t-\tworldno 900002 scene\n"
    local newest, found, world = coop8_lobby_parse_events(text)
    want("newest", newest, 4)
    want("starts", #found, 1)
    want("world talk", #world .. " " .. world[1].n .. " " .. world[1].text .. " / " .. world[2].text, "2 2 worldask 900001 1 / worldno 900002 scene")
    -- the setting
    local it = coop8_menu_joining_item
    local _, a = it.label() it.run() local _, b = it.label() local g1 = coop8_join_world it.run() local _, c = it.label()
    want("Joining goes round", a == c and a ~= b, true)
    want("Joining's values", (a == "The host's world" or b == "The host's world") and (a == "My own save" or b == "My own save"), true)
    want("Joining is set", g1 ~= coop8_join_world and (g1 == "host" or g1 == "own"), true)
end)
coop8_send_event, coop8_hostworld_ask = real_send, real_ask
for k in pairs({ role = 1, phase = 1, t = 1, host_chapter = 1, host_flows = 1, rounds = 1, ask_t = 1, msg = 1, msg_t = 1, msg_force = 1 }) do J[k] = keep[k] end
if not ok then return (tostring(err):find("^SKIP") and "" or "FAIL error: ") .. tostring(err) end
return #bad == 0 and "PASS the host's world in the join, the lobby and the menus" or "FAIL " .. table.concat(bad, "; ")
