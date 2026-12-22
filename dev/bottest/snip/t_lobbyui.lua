-- t_lobbyui.lua (bot test, the lobby's native screen, 2026-12-21): coop8_lobbyui.lua's screen in the menu's own GUI,
-- through a stood-in hosting session with two members and the real lobby page. Bot at the main menu, the game's own
-- list. Answers "running", then TLU.result. Phases:
--   up     the lobby page opened: the screen built in the menu's GUI, the title, the session's rows in capitals (a
--          name with <tags>, a tab and 60 letters cleaned and cut), the card, a rule per row of the page, two tags
--          with their status and icon (a long name cut), the game's list left-aligned in the column, no logo; the
--          menu holds two more children (ours), the back panel one more
--   ready  the guest ready: the card says so, the tag says READY
--   over   another of the game's screens over the menu: nothing of ours shown, coop8_lobbyui_tags gives nil
--   back   the menu again: shown again
--   (at every phase: the game's own rows keep their font, size, glow and shadow: the first version of the screen
--          copied a new text's plain style ONTO a row at each build, and the whole main menu ended in big letters)
--   off    Back out of the lobby: nothing of ours left in the menu (the children counted before), the list, its rows
--          and the logo as the game has them; then built and taken off 200 times in one go: still nothing left
local function menu()
    local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local go = sc:call("findGameObject(System.String)", "GUIMainMenu")
    return go and go:call("getComponent(System.Type)", sdk.typeof("app.GUIMainMenu"))
end
if not menu() then return "SKIP: not at the main menu" end      -- (run_tests.py runs it in play too)
-- the style of every row of the game's list, as one text (rows_plain: nil when each is the game's: the menu's font,
-- size 24, glow and shadow on; the rows there are differ with the page)
local function rows_style()
    local function child(x, name) local k = x and x:call("get_Child") local n = 0 while k and n < 60 and k:call("get_Name") ~= name do k = k:call("get_Next") n = n + 1 end return k end
    local gui = menu():call("get_GameObject"):call("getComponent(System.Type)", sdk.typeof("via.gui.GUI"))
    local sl = child(child(child(gui:call("get_View"), "main"), "c_layout"), "sl_list")
    local t, k, n = {}, sl and sl:call("get_Child"), 0
    while k and n < 20 do
        local m = child(k, "m_name")
        if m then
            local fs = m:call("get_FontSize")
            t[#t + 1] = string.format("%s %.0f/%s/%s/%s", k:call("get_Name"), fs and fs.w or -1, tostring(m:call("get_FontSlot")), tostring(m:call("get_GlowEnable")), tostring(m:call("get_ShadowEnable")))
        end
        k = k:call("get_Next")
        n = n + 1
    end
    table.sort(t)
    return table.concat(t, ", "), t
end
local function rows_plain()
    local all, t = rows_style()
    if #t < 3 then return "rows " .. #t end
    for _, r in ipairs(t) do if not r:find(" 24/2/true/true", 1, true) then return all end end
    return nil
end
if not (coop8_lobbyui_state and coop8_lobbyui_tags and coop8_lobbyui_cycle) then return "FAIL coop8_lobbyui missing" end
if coop8_gamemenu_state("main") ~= "game" then return "FAIL: not at the main menu's own list" end
local LONG = "<b>Me</b>\t" .. string.rep("z", 60)
local function session(ready)
    return { state = "hosting", type = "invite", lobby = "109775241000000001", owner = "1", owner_name = LONG,
        peer = "2", peer_name = "Friend", members = 2, error = "-",
        members_list = { { id = "1", name = LONG, host = true, me = true, ready = false, diff = "Hardcore", look = "ethan", view = "tps" },
            { id = "2", name = "A friend with a very long name here", ready = ready, look = "heisenberg", view = "fps" } } }
end
TLU = { t0 = os.clock(), bad = {}, n = 0, phase = "settle", saved = coop8_session_fake, saved_model = coop8_lobbyui_model }
local function w(what, ok, info) TLU.n = TLU.n + 1 if not ok then TLU.bad[#TLU.bad + 1] = what .. (info ~= nil and (": " .. tostring(info)) or "") end end
local function finish()
    if TLU.real_screen then coop8_menu_game_screen = TLU.real_screen TLU.real_screen = nil end
    while coop8_gamemenu_state("main") == "page" do if not coop8_gamemenu_back("main") then break end end
    coop8_session_fake, coop8_stage_fake_members, coop8_lobbyui_model = TLU.saved, nil, TLU.saved_model
    TLU.result = #TLU.bad == 0 and ("TLU PASS " .. TLU.n) or ("FAIL " .. table.concat(TLU.bad, "; "))
end
coop8_lobbyui_model = nil
if rows_plain() then
    TLU = nil
    return "FAIL: the menu's rows aren't in the game's style before the test (a restart of the game puts them back)"
end
local function len(s) return utf8.len(s) or #s end
local step = {}
-- (what another test just took off the menu stays in it for 2 s: counted before that, "as before" was one too many)
function step.settle()
    if os.clock() - TLU.t0 < 3 then return end
    local s0, g0 = coop8_lobbyui_state(), coop8_gamemenu_look_state()
    TLU.s0, TLU.g0, TLU.t0, TLU.phase = s0, g0, os.clock(), "up"
    w("before: nothing built", s0.built == false and (s0.children or 0) > 0, tostring(s0.built) .. " " .. tostring(s0.children))
    coop8_session_fake = session(false)
    coop8_stage_fake_members = coop8_session_fake.members_list
    if not coop8_gamemenu_open("main", coop8_lobby_root_page()) then w("the page opens", false) finish() end
end
function step.up()
    local u = coop8_lobbyui_state()
    if not (u.built and u.visible and u.t == 1 and #u.tags >= 2 and u.tags[1].icon and u.tags[2].icon and not u.fade) then
        if u.ready == false then w("the screen can't be made here", false) finish() return end
        if os.clock() - TLU.t0 > 25 then w("not up in 25 s", false, "built " .. tostring(u.built) .. " t " .. tostring(u.t) .. " tags " .. #u.tags) finish() end
        return
    end
    w("ready", coop8_lobbyui_ready() == true)
    w("in the menu's GUI", u.in_gui == true)
    w("two more children in the menu", u.children == TLU.s0.children + 2, tostring(u.children) .. "/" .. tostring(TLU.s0.children))
    w("one more in the back panel", u.bg_children == TLU.s0.bg_children + 1, tostring(u.bg_children) .. "/" .. tostring(TLU.s0.bg_children))
    w("title", u.title == "CO-OP LOBBY" and u.title_text == "CO-OP LOBBY", tostring(u.title) .. "/" .. tostring(u.title_text))
    w("the menu's font", u.font == 2, u.font)
    local by = {}
    for _, r in ipairs(u.rows) do by[r.label] = r.value end
    w("row Session", by["SESSION"] == "INVITE ONLY", by["SESSION"])
    w("row Players", by["PLAYERS"] == "2/2", by["PLAYERS"])
    w("row Difficulty", by["DIFFICULTY"] == "HARDCORE", by["DIFFICULTY"])
    local host = by["HOST"] or ""
    w("row Host cleaned", host:sub(1, 3) == "BME" and not host:find("[<>%c]"), host)
    w("row Host cut", len(host) <= 33, len(host))
    w("card cap", u.card.cap == "YOUR SESSION", u.card.cap)
    w("card head", u.card.head:sub(1, 12) == "WAITING FOR " and len(u.card.head) <= 39, u.card.head)
    local top = coop8_gamemenu_top("main")
    local n = top and top.texts and #top.texts or 0
    w("a rule per row", n >= 4 and u.seps == math.min(7, n), tostring(u.seps) .. "/" .. n)
    w("tag 1", u.tags[1].status == "HOST" and u.tags[1].view == "tps", tostring(u.tags[1].status) .. " " .. tostring(u.tags[1].view))
    w("tag 2", u.tags[2].status == "NOT READY" and u.tags[2].view == "fps", tostring(u.tags[2].status) .. " " .. tostring(u.tags[2].view))
    w("tag 2 name cut", len(u.tags[2].name) <= 21 and u.tags[2].name:sub(1, 8) == "A friend", u.tags[2].name)
    w("tags apart, on the picture", u.tags[2].x - u.tags[1].x > 80 and u.tags[1].x > 500 and u.tags[2].x < 1920 and u.tags[1].y > 40 and u.tags[1].y < 700,
        string.format("%.0f,%.0f %.0f,%.0f", u.tags[1].x, u.tags[1].y, u.tags[2].x, u.tags[2].y))
    local g = coop8_gamemenu_look_state()
    w("list in the column", g.list_x == 286 and g.list_y == 462, tostring(g.list_x) .. "," .. tostring(g.list_y))
    w("rows left-aligned", g.rows_left == true)
    w("no logo", g.logo_visible == false)
    w("up: the game's rows keep their style", rows_plain() == nil, rows_plain())
    TLU.t1, TLU.phase = os.clock(), "ready"
    coop8_session_fake = session(true)
    coop8_stage_fake_members = coop8_session_fake.members_list
end
function step.ready()
    if os.clock() - TLU.t1 < 0.6 then return end
    local u = coop8_lobbyui_state()
    w("ready: card", u.card.head == "EVERYONE IS READY", u.card.head)
    w("ready: tag", u.tags[2] and u.tags[2].status == "READY", u.tags[2] and u.tags[2].status)
    TLU.real_screen = coop8_menu_game_screen
    coop8_menu_game_screen = function() return "other" end
    TLU.t1, TLU.phase = os.clock(), "over"
end
function step.over()
    if os.clock() - TLU.t1 < 0.5 then return end
    local u = coop8_lobbyui_state()
    w("under another screen: hidden", u.built == true and u.visible == false, tostring(u.built) .. " " .. tostring(u.visible))
    w("under another screen: no tags", coop8_lobbyui_tags({}) == nil)
    coop8_menu_game_screen = TLU.real_screen
    TLU.real_screen = nil
    TLU.t1, TLU.phase = os.clock(), "back"
end
function step.back()
    if os.clock() - TLU.t1 < 0.5 then return end
    local u = coop8_lobbyui_state()
    w("the menu again: shown", u.visible == true and #u.tags == 2, tostring(u.visible) .. " " .. #u.tags)
    w("Back", coop8_gamemenu_back("main") == true)
    TLU.t1, TLU.phase = os.clock(), "off"
end
function step.off()
    if os.clock() - TLU.t1 < 1.0 then return end
    local u, g = coop8_lobbyui_state(), coop8_gamemenu_look_state()
    w("off: not built", u.built == false)
    w("off: the menu's children as before", u.children == TLU.s0.children and u.bg_children == TLU.s0.bg_children,
        tostring(u.children) .. "/" .. tostring(TLU.s0.children) .. " " .. tostring(u.bg_children) .. "/" .. tostring(TLU.s0.bg_children))
    w("off: list back", g.list_x == TLU.g0.list_x and g.list_y == TLU.g0.list_y, tostring(g.list_x) .. "," .. tostring(g.list_y))
    w("off: the game's rows keep their style", rows_plain() == nil, rows_plain())
    w("off: rows centred, logo", g.rows_left == false and g.logo_visible == TLU.g0.logo_visible, tostring(g.rows_left) .. " " .. tostring(g.logo_visible))
    local made = coop8_lobbyui_cycle(200)
    local u2 = coop8_lobbyui_state()
    w("200 times: all made", made == 200, made)
    w("200 times: the game's rows keep their style", rows_plain() == nil, rows_plain())
    w("200 times: nothing left", u2.built == false and u2.children == TLU.s0.children and u2.bg_children == TLU.s0.bg_children,
        tostring(u2.children) .. " " .. tostring(u2.bg_children))
    finish()
end
TLU_step = function()
    if not TLU or TLU.result or os.clock() - TLU.t0 < 1.0 then return end
    local ok, err = pcall(step[TLU.phase])
    if not ok then TLU.bad[#TLU.bad + 1] = "error in " .. tostring(TLU.phase) .. ": " .. tostring(err) pcall(finish) end
end
if not TLU_hooked then
    TLU_hooked = true
    re.on_frame(function() if TLU_step then TLU_step() end end)
end
return "running"
