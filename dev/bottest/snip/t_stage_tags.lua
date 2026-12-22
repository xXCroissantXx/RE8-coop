-- t_stage_tags.lua (bot test, the co-op lobby plan Task 6): over each body in the lobby's field, the member's name,
-- their status (Host / Ready / Not ready) and their view's icon. Bot at the main menu. Answers "running", then
-- TST.result:
--   two members (the host, Ethan, third person, ready; a guest, Rose, first person, not ready): two tags, "Host" and
--   "Not ready", each over its body's head (above it, within 60 px across), each with its icon;
--   a name carrying <tags>, a tab and 200 characters comes out without them, 32 characters at most;
--   a member with no data yet: their name only;
--   another of the game's screens over the menu (coop8_menu_game_screen "other", stood in for here): no tags, the
--   lobby's screen hidden; back to the menu: the tags again;
--   without the lobby's native screen (the look off, the bodies still up): name and status still drawn, no icon.
-- (2026-12-21: the tags are coop8_lobbyui.lua's, in the menu's GUI, while the lobby shows.)
local function at_menu()
    local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local go = sc and sc:call("findGameObject(System.String)", "GUIMainMenu")
    return go and go:call("getComponent(System.Type)", sdk.typeof("app.GUIMainMenu"))
end
if not at_menu() then return "SKIP: not at the main menu" end      -- (run_tests.py runs it in play too)
if not (coop8_stage_tags and coop8_stage_tag_text) then return "FAIL coop8_stage_tags missing" end
local bad, n = {}, 0
local function want(what, ok, info) n = n + 1 if not ok then bad[#bad + 1] = what .. (info ~= nil and (": " .. tostring(info)) or "") end end
local name, status = coop8_stage_tag_text({ name = "<b>x</b>\tY" .. string.rep("z", 200), host = false, ready = true, look = "rose", view = "fps" })
want("name cleaned", not name:find("[<>\t]"), name)
want("name length", #name <= 32, #name)
want("ready status", status, "Ready")
local _, st2 = coop8_stage_tag_text({ name = "New", host = false, ready = false })
want("no data: no status", st2 == nil, st2)
local _, st3 = coop8_stage_tag_text({ name = "H", host = true, ready = false, view = "tps" })
want("host status", st3, "Host")
TST = { t0 = os.clock(), bad = bad, n = n }
coop8_gamemenu_lobby_look(true)
coop8_stage_fake_members = { { id = "1", name = "Host", host = true, ready = true, look = "ethan", view = "tps" },
    { id = "2", name = "Guest", host = false, ready = false, look = "rose", view = "fps" } }
local function finish()
    coop8_stage_fake_members = nil
    coop8_gamemenu_lobby_look(false)
    TST.result = #TST.bad == 0 and ("TST PASS " .. TST.n) or ("FAIL " .. table.concat(TST.bad, "; "))
end
local function check()
    local tags, bodies = coop8_stage_tags(), coop8_stage_bodies()
    if #tags < 2 or #bodies < 2 or not (bodies[1].shown and bodies[2].shown) or not (tags[1].x and tags[2].x) then
        if os.clock() - TST.t0 > 20 then TST.bad[#TST.bad + 1] = "no two tags in 20 s (" .. #tags .. ")" finish() end
        return
    end
    local function w(what, ok, info) TST.n = TST.n + 1 if not ok then TST.bad[#TST.bad + 1] = what .. (info ~= nil and (": " .. tostring(info)) or "") end end
    w("status 1", tags[1].status == "Host", tags[1].status)
    w("status 2", tags[2].status == "Not ready", tags[2].status)
    w("name 2", tags[2].name == "Guest", tags[2].name)
    for i = 1, 2 do
        local b = bodies[i]
        local head = draw.world_to_screen(Vector3f.new(b.pos.x, b.pos.y + 1.6, b.pos.z))
        w("tag " .. i .. " over the head", head ~= nil and tags[i].y < head.y and math.abs(tags[i].x - head.x) < 60,
            head and string.format("tag %.0f,%.0f head %.0f,%.0f", tags[i].x, tags[i].y, head.x, head.y) or "no head")
        w("icon " .. i, tags[i].icon_shown == true)
    end
    w("views", tags[1].view == "tps" and tags[2].view == "fps", tostring(tags[1].view) .. "/" .. tostring(tags[2].view))
    -- another screen over the menu
    TST.real_screen = coop8_menu_game_screen
    coop8_menu_game_screen = function() return "other" end
    TST.phase, TST.t1 = "over", os.clock()
end
local function check_over()
    if os.clock() - TST.t1 < 0.5 then return end
    local function w(what, ok, info) TST.n = TST.n + 1 if not ok then TST.bad[#TST.bad + 1] = what .. (info ~= nil and (": " .. tostring(info)) or "") end end
    w("under another screen: no tags", #coop8_stage_tags() == 0, #coop8_stage_tags())
    w("under another screen: the lobby's screen hidden", coop8_lobbyui_state().visible == false)
    coop8_menu_game_screen = TST.real_screen
    TST.phase, TST.t1 = "back", os.clock()
end
local function check_back()
    if os.clock() - TST.t1 < 0.5 then return end
    TST.n = TST.n + 1
    if #coop8_stage_tags() ~= 2 then TST.bad[#TST.bad + 1] = "back on the menu: tags " .. #coop8_stage_tags() end
    coop8_gamemenu_lobby_look(false)
    TST.phase, TST.t1 = "plain", os.clock()
end
local function check_plain()
    if os.clock() - TST.t1 < 0.8 then return end
    local function w(what, ok, info) TST.n = TST.n + 1 if not ok then TST.bad[#TST.bad + 1] = what .. (info ~= nil and (": " .. tostring(info)) or "") end end
    local tags = coop8_stage_tags()
    w("plain: two tags", #tags == 2, #tags)
    w("plain: name and status, no icon", tags[2] ~= nil and tags[2].name == "Guest" and tags[2].status == "Not ready" and tags[2].icon_shown == false,
        tags[2] and (tostring(tags[2].name) .. " " .. tostring(tags[2].status) .. " " .. tostring(tags[2].icon_shown)))
    finish()
end
-- (the frame hook is installed once and calls this run's step: a run again uses its own code)
TST_step = function()
    if not TST or TST.result or os.clock() - TST.t0 < 1.0 then return end
    local ok, err = pcall(TST.phase == "over" and check_over or TST.phase == "back" and check_back or TST.phase == "plain" and check_plain or check)
    if not ok then
        if TST.real_screen then coop8_menu_game_screen = TST.real_screen end
        TST.bad[#TST.bad + 1] = "error: " .. tostring(err) pcall(finish)
    end
end
if not TST_hooked2 then
    TST_hooked2 = true
    re.on_frame(function() if TST_step then TST_step() end end)
end
return "running"
