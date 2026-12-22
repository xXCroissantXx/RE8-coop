-- t_menu_wheel.lua (bot test, 2026-12-21): a page with fewer lines than the game's own list doesn't scroll. Owner, of
-- the co-op lobby (5 lines, the game's list 7): "If I scroll down I see online store option pop up and I cant scroll
-- back up to start the game". The mouse wheel is the list's own next() / prev(): past the last line of a page it went
-- on into the game's entries (the list still counted 7: ItemMax), its rows slid up one and stayed there. Here: next()
-- on a page's last line lands on its first with every row where it was, prev() on the first on the last; the same
-- after a shorter page was over it; and the game's own list afterwards counts its own lines again.
-- Bot at the main menu, the game's own list. Answers "running", then TMW.result.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local mgo = scene:call("findGameObject(System.String)", "GUIMainMenu")
local m = mgo and mgo:call("getComponent(System.Type)", sdk.typeof("app.GUIMainMenu"))
if not m then return "SKIP: not at the main menu" end
if type(coop8_gamemenu_open) ~= "function" then return "FAIL coop8_gamemenu missing" end
if coop8_gamemenu_state("main") ~= "game" then return "FAIL a page is open" end
local sl, l = m:call("get_scrollList"), m:get_field("selectMenuList")
TMW = { bad = {}, n = 0, phase = 1, frames = 0 }
local T = TMW
local function want(what, ok, info) T.n = T.n + 1 if not ok then T.bad[#T.bad + 1] = what .. (info ~= nil and (": " .. tostring(info)) or "") end end
-- the rows as drawn: "y text" of each row in view, the selection and the scroll
local function rows()
    local out = {}
    for _, it in ipairs(coop8_elements(sl:call("get_Items"))) do
        if it:call("get_Visible") then
            local c = it:call("get_Child")
            while c and c:call("get_Name") ~= "m_name" do c = c:call("get_Next") end
            out[#out + 1] = string.format("%.0f %s", it:call("get_Position").y, c and safe(c.call, c, "get_Message") or "?")
        end
    end
    return table.concat(out, " | ")
end
local function at(i)
    sl:call("setCursorIndex(System.Int32, System.Boolean)", i, false)
    sl:call("setSelectedIndex(System.Int32, System.Boolean)", i, false)
end
local function state() return string.format("selected %s scroll %s: %s", tostring(sl:call("get_SelectedIndex")), tostring(sl:call("get_ScrollIndex")), rows()) end
local function page(n)
    local lines = {}
    for i = 1, n do lines[i] = { label = "Wheel " .. i } end
    return { title = "T", lines = lines }
end
T.game = { count = l:call("get_Count"), max = sl:call("get_ItemMax") }
local WAIT = 6
local steps = {
    function() want("a page opens", coop8_gamemenu_open("main", page(3)) == true) end,
    function() T.rows3 = rows() at(2) sl:call("next") end,            -- (the wheel, down, on the last line)
    function()
        want("3 lines: down on the last line is the first", sl:call("get_SelectedIndex") == 0 and sl:call("get_ScrollIndex") == 0, state())
        want("3 lines: every row where it was", rows() == T.rows3, rows() .. " (was " .. tostring(T.rows3) .. ")")
        at(0) sl:call("prev")                                         -- (up, on the first)
    end,
    function()
        want("3 lines: up on the first line is the last", sl:call("get_SelectedIndex") == 2 and sl:call("get_ScrollIndex") == 0, state())
        want("3 lines: every row where it was (up)", rows() == T.rows3, rows())
        want("a shorter page opens over it", coop8_gamemenu_open("main", page(2)) == true)
    end,
    function() T.rows2 = rows() at(1) sl:call("next") end,
    function()
        want("2 lines: down on the last line is the first", sl:call("get_SelectedIndex") == 0 and rows() == T.rows2, state())
        coop8_gamemenu_back("main")
    end,
    function() at(2) sl:call("next") end,
    function()
        want("back on 3 lines: down on the last line is the first", sl:call("get_SelectedIndex") == 0 and sl:call("get_ScrollIndex") == 0, state())
        want("back on 3 lines: every row where it was", rows() == T.rows3, rows())
        coop8_gamemenu_back("main")
    end,
    function()
        want("the game's list: its own lines counted again", sl:call("get_ItemCount") == T.game.count and sl:call("get_ItemMax") == T.game.max,
            tostring(sl:call("get_ItemCount")) .. " / " .. tostring(sl:call("get_ItemMax")) .. " (want " .. T.game.count .. " / " .. T.game.max .. ")")
        T.rows_game = rows()
        at(T.game.count - 1) sl:call("next")
    end,
    function()
        want("the game's list: down on the last line is the first", sl:call("get_SelectedIndex") == 0 and rows() == T.rows_game, state())
    end,
}
TMW_step = function()
    T.frames = T.frames + 1
    if T.frames < WAIT then return end
    T.frames = 0
    local f = steps[T.phase]
    if not f then
        T.result = #T.bad == 0 and ("TMW PASS " .. T.n) or ("FAIL " .. table.concat(T.bad, "; "))
        return
    end
    T.phase = T.phase + 1
    f()
end
if not TMW_hooked then
    TMW_hooked = true
    re.on_frame(function()
        if not TMW or TMW.result then return end
        local ok, err = pcall(TMW_step)
        if not ok then
            TMW.result = "FAIL error: " .. tostring(err)
            pcall(function() while coop8_gamemenu_state("main") == "page" do coop8_gamemenu_back("main") end end)
        end
    end)
end
return "running"
