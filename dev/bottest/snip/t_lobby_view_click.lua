-- t_lobby_view_click.lua (bot test, 2026-12-21): a click on your own first/third person icon in the lobby changes your
-- view (owner: "when you click your POV icon in the co op lobby it changes which POV you use"). Bot at the main menu,
-- the pointer stood in for (coop8_stage_pointer_fake = { x, y in the menu GUI's 1920x1080, down }). Answers "running",
-- then TVC.result:
--   the pointer on our own icon: it answers (bigger), nothing changes yet; a press: the game's own two settings
--   (GameRecordManager.isTPSMode, SceneTransitionManager.isBootTPSModeFlg) and our tag change at once; held on, no
--   second change; the next press: back;
--   a press on the friend's icon, beside ours, or begun elsewhere and slid on: nothing;
--   another of the game's screens over the menu: nothing. The view is left as it was found.
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local go = sc and sc:call("findGameObject(System.String)", "GUIMainMenu")
if not (go and go:call("getComponent(System.Type)", sdk.typeof("app.GUIMainMenu"))) then return "SKIP: not at the main menu" end
if type(coop8_lobby_set_view) ~= "function" or type(coop8_lobby_view) ~= "function" then return "FAIL coop8_lobby_set_view missing" end
local grm, stm = sdk.get_managed_singleton("app.GameRecordManager"), sdk.get_managed_singleton("app.SceneTransitionManager")
TVC = { t0 = os.clock(), bad = {}, n = 0, first = grm:call("isTPSMode") == true, boot = stm:call("get_isBootTPSModeFlg") == true, step = 0 }
local T = TVC
local function w(what, ok, info) T.n = T.n + 1 if not ok then T.bad[#T.bad + 1] = what .. (info ~= nil and (": " .. tostring(info)) or "") end end
local function game() return grm:call("isTPSMode") == true, stm:call("get_isBootTPSModeFlg") == true end
local function tag(slot) for _, t in ipairs(coop8_stage_tags()) do if t.slot == slot then return t end end end
local function pointer(x, y, down) coop8_stage_pointer_fake = { x = x, y = y, down = down } end
local function text(v) return v and "tps" or "fps" end
coop8_lobby_set_view(false)
coop8_gamemenu_lobby_look(true)
coop8_stage_fake_members = { { id = "1", name = "Me", host = true, me = true, ready = true, look = "ethan", view = "fps" },
    { id = "2", name = "Friend", host = false, ready = false, look = "rose", view = "fps" } }
pointer(5, 5, false)
local function finish()
    coop8_stage_pointer_fake, coop8_stage_fake_members = nil, nil
    if T.screen then coop8_menu_game_screen = T.screen T.screen = nil end
    coop8_lobby_set_view(T.first)
    pcall(stm.call, stm, "set_isBootTPSModeFlg", T.boot)
    coop8_gamemenu_lobby_look(false)
    T.result = #T.bad == 0 and ("TVC PASS " .. T.n) or ("FAIL " .. table.concat(T.bad, "; "))
end
local function is(what, tps)
    local a, b = game()
    local t = tag(1)
    w(what .. ": the game's view", a == tps, text(a))
    w(what .. ": the start's view", b == tps, text(b))
    w(what .. ": our tag", t ~= nil and t.view == text(tps), t and t.view)
    w(what .. ": the friend's tag", tag(2) ~= nil and tag(2).view == "fps", tag(2) and tag(2).view)
end
local mine, theirs
local steps = {
    function() mine, theirs = tag(1).icon_at, tag(2).icon_at w("icon places", mine ~= nil and theirs ~= nil) if not (mine and theirs) then return finish() end
        T.size0 = mine.size pointer(mine.x, mine.y, false) end,
    function() is("only over it", false) w("it answers the pointer", tag(1).icon_at.size > T.size0, tag(1).icon_at.size) pointer(mine.x, mine.y, true) end,
    function() is("pressed", true) end,
    function() is("held", true) pointer(mine.x, mine.y, false) end,
    function() is("let go", true) pointer(mine.x + 8, mine.y - 8, true) end,
    function() is("pressed again", false) pointer(theirs.x, theirs.y, false) end,
    function() w("the friend's doesn't answer", tag(2).icon_at.size == T.size0, tag(2).icon_at.size) pointer(theirs.x, theirs.y, true) end,
    function() is("the friend's pressed", false) pointer(mine.x, mine.y, true) end,        -- (slid on with the button down)
    function() is("slid on", false) pointer(mine.x, mine.y + 90, false) end,
    function() pointer(mine.x, mine.y + 90, true) end,
    function() is("beside it", false) pointer(mine.x, mine.y, false) T.screen = coop8_menu_game_screen coop8_menu_game_screen = function() return "other" end end,
    function() pointer(mine.x, mine.y, true) end,
    function() local a = game() w("under another screen", a == false, text(a)) end,
    function() finish() end,
}
re.on_frame(function()
    if TVC ~= T or T.result then return end
    if T.step == 0 then
        local a, b = tag(1), tag(2)
        if a and b and a.icon_shown and b.icon_shown then T.step, T.wait = 1, 0
        elseif os.clock() - T.t0 > 20 then w("two tags with icons in 20 s", false, #coop8_stage_tags()) finish() end
        return
    end
    T.wait = T.wait + 1
    if T.wait % 4 ~= 0 then return end                       -- a few frames for each
    local f = steps[T.step]
    T.step = T.step + 1
    local ok, err = pcall(f)
    if not ok then w("step " .. (T.step - 1), false, err) finish() end
end)
return "running"
