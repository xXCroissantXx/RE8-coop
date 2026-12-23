-- t_click_row.lua (bot test, at the main menu; TCK.result): a click that opens or closes a page leaves the cursor on the clicked row
-- (the pointer still rests there), or the page's last line where the page is shorter. The click is given to the menu script as its
-- hook gives it (S.pending with mouse = true), no real mouse: a page of 3 lines opened from the list's 4th row, a page of 4 from
-- its child by a right click's row; what the game's own list says a moment later counts (it may move its cursor by itself).
if coop8_in_play and coop8_in_play() then return "SKIP: not at the main menu" end
local S = coop8_gamemenu_data.main or coop8_gamemenu_data
local real = coop8_gamemenu_register
TCK = { result = nil, t = os.clock(), step = 0, log = {}, gen = (TCK and TCK.gen or 0) + 1, ran = nil }
local ME, GEN = TCK, TCK.gen
local function L(name, f) return { label = name, hint = "", run = f or function() ME.ran = name end } end
local small = function() return { title = "Test 3", lines = { L("One"), L("Two"), L("Back", function() coop8_gamemenu_back("main") end) } } end
local parent = function() return { title = "Test 4", lines = { L("L1"), L("L2"), L("L3"), L("L4") } } end
local function list()
    local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local go = sc:call("findGameObject(System.String)", "GUIMainMenu")
    local m = go:call("getComponent(System.Type)", sdk.typeof("app.GUIMainMenu"))
    return m:call("get_scrollList")
end
local function look(tag)
    local sl = list()
    ME.log[#ME.log + 1] = string.format("%s: selected %s cursor %s scroll %s of %s/%s", tag, tostring(sl:call("get_SelectedIndex")), tostring(sl:call("get_CursorIndex")),
        tostring(sl:call("get_ScrollIndex")), tostring(sl:call("get_ItemCount")), tostring(sl:call("get_ItemMax")))
    return sl:call("get_SelectedIndex")
end
local function at(sel) local sl = list() sl:call("setCursorIndex(System.Int32, System.Boolean)", sel, false) sl:call("setSelectedIndex(System.Int32, System.Boolean)", sel, false) end
local bad = {}
local function want(name, got, w) if got ~= w then bad[#bad + 1] = name .. ": " .. tostring(got) .. ", wanted " .. w end end
local steps = {
    { 0.2, function() S.root_was = S.root coop8_gamemenu_register = function() end S.root = small at(3) end },
    { 0.4, function() look("list") S.pending = { open = true, row = 3, mouse = true } end },
    { 0.1, function() look("3 lines, soon") end },
    { 1.0, function() want("a page of 3 opened by a click on row 4", look("3 lines"), 2) end },
    { 0.1, function() S.pending = { run = 2, mouse = true } end },
    { 1.0, function() want("its Back line clicked: the list's row 3", look("list again"), 2) end },
    { 0.2, function() S.root = parent at(3) end },
    { 0.4, function() S.pending = { open = true, row = 3, mouse = true } end },
    { 1.0, function() want("a page of 4 opened by a click on row 4", look("4 lines"), 3) coop8_gamemenu_open("main", small()) end },
    { 0.5, function() at(0) end },
    { 0.3, function() S.act = { mouse = true, row = 0 } coop8_gamemenu_back("main") S.act = nil end },
    { 1.0, function() want("back to it by a right click on row 1", look("4 lines again"), 0) end },
    { 0.1, function() coop8_gamemenu_register = real S.root, S.root_was = S.root_was, nil coop8_gamemenu_back("main") end },
}
re.on_frame(function()
    if TCK ~= ME or ME.gen ~= GEN or ME.result then return end
    local s = steps[ME.step + 1]
    if not s then ME.result = (#bad == 0 and "PASS " or "FAIL " .. table.concat(bad, "; ") .. " | ") .. table.concat(ME.log, " | ") return end
    if os.clock() - ME.t < s[1] then return end
    ME.t, ME.step = os.clock(), ME.step + 1
    local ok, e = pcall(s[2])
    if not ok then ME.result = "FAIL step " .. ME.step .. ": " .. tostring(e) end
end)
return "running"
