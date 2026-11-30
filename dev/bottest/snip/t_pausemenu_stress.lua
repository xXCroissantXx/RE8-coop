-- t_pausemenu_stress.lua (bot test, 2026-11-30): with the pause menu open, PMS_CYCLES (default 100) rounds of: open a
-- test page of 1-6 lines (sometimes a second one on it), the game's setupScrollList as on a cursor move, back to the
-- game's list. After each round the game's data must be its own five items plus our Co-op entry once (no front items
-- left), six rows, "Co-op" on the third. Answers "running", then TPMS.result. Test pages only: no line is run.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local function pm_now()
    local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local go = sc:call("findGameObject(System.String)", "GUIPause")
    return go and go:call("get_DrawSelf") and go:call("getComponent(System.Type)", sdk.typeof("app.GUIPauseMenu")) or nil
end
local pm = pm_now()
if not pm then return "SKIP: the pause menu isn't open" end
if coop8_pausemenu_state() ~= "game" then return "FAIL: a page shows already" end
local GAME = { 518296021, 2351073725, 2351073725, 94376261, 1953507094, 3184427126 }
local function data_ok(p)
    local l = p:call("getMenuData"):get_field("Items")
    local n = l:call("get_Count")
    if n ~= #GAME then return false, "items " .. n end
    for i = 0, n - 1 do
        local h = l:call("get_Item", i):get_field("MenuItemID"):get_field("Hash")
        if h ~= GAME[i + 1] then return false, "item " .. i .. " is " .. tostring(h) end
    end
    local sl = p:call("get_scrollList")
    if sl:call("get_ItemCount") ~= 6 then return false, "rows " .. tostring(sl:call("get_ItemCount")) end
    local rows = sl:call("get_Items"):get_elements()
    local c = rows[3] and rows[3]:call("get_Child")
    while c and c:call("get_Name") ~= "m_name" do c = c:call("get_Next") end
    if not c or c:call("get_Message") ~= "Co-op" then return false, "third row reads " .. tostring(c and c:call("get_Message")) end
    return true, "ok"
end
local function front_now(p)              -- Options items before Restart (the pages' front ones)
    local l = p:call("getMenuData"):get_field("Items")
    for i = 0, l:call("get_Count") - 1 do
        if l:call("get_Item", i):get_field("MenuItemID"):get_field("Hash") == 518296021 then return i end
    end
    return -1
end
local function page(n)
    local lines = {}
    for i = 1, n do lines[i] = { label = "L" .. i, hint = "", run = function() end } end
    return { title = "T" .. n, lines = lines }
end
local ME = { t0 = os.clock(), i = 0, want = PMS_CYCLES or 100, step = 0, bad = nil }
TPMS = ME
re.on_frame(function()
    if TPMS ~= ME or ME.result then return end
    local p = pm_now()
    if not p then ME.result = "FAIL the pause menu closed at round " .. ME.i return end
    local ok, err = pcall(function()
        if ME.step == 0 then
            ME.i = ME.i + 1
            local n = (ME.i % 6) + 1
            if not coop8_pausemenu_open(page(n)) then error("open failed at round " .. ME.i) end
            if ME.i % 3 == 0 then coop8_pausemenu_open(page(7 - n)) ME.two = true else ME.two = false end
            ME.step = 1
        elseif ME.step == 1 then
            p:call("setupScrollList")                          -- as on a cursor move
            local sl = p:call("get_scrollList")
            local want = math.min(#(coop8_pausemenu_top().lines), 6)
            if sl:call("get_ItemCount") ~= want then error("a page of " .. want .. " showed " .. sl:call("get_ItemCount") .. " rows") end
            if front_now(p) ~= 8 then error("front " .. tostring(front_now(p)) .. " under a page (want 8)") end
            ME.step = 2
        elseif ME.step == 2 then
            coop8_pausemenu_back()
            if ME.two then coop8_pausemenu_back() end
            ME.step = 3
        elseif ME.step == 3 then
            local good, why = data_ok(p)
            if not good then error("round " .. ME.i .. ": " .. why) end
            ME.step = 0
            if ME.i >= ME.want then ME.result = "PASS " .. ME.i .. " rounds: the game's data and rows as they were each time, Co-op once" end
        end
    end)
    if not ok then
        ME.result = "FAIL " .. tostring(err)
        while coop8_pausemenu_state() == "page" do coop8_pausemenu_back() end
    end
end)
return "running " .. ME.want .. " rounds"
