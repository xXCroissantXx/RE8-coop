-- t_gamemenu.lua (bot test, plan Task 2): the "Co-op" line in the game's main menu list and a page shown in it. At
-- the main menu. Stages (TGM_STAGE): 1 = the line after the game's setup, exactly once even after it runs again
-- (RF1), then a page opens; 2 (a second later) = the page's rows; then back; 3 = the game's own list again, in order,
-- with the Co-op line. Prints "TGM <stage> PASS ..." / "TGM <stage> FAIL ...".
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local stage = TGM_STAGE or 1
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local mgo = scene:call("findGameObject(System.String)", "GUIMainMenu")
local m = mgo and mgo:call("getComponent(System.Type)", sdk.typeof("app.GUIMainMenu"))
if not m then return "SKIP: not at the main menu" end
local l, sl = m:get_field("selectMenuList"), m:call("get_scrollList")
local function texts()
    local out = {}
    local items = sl:call("get_Items"):get_elements()
    for i = 1, sl:call("get_ItemCount") do
        local c = items[i] and items[i]:call("get_Child")
        while c and c:call("get_Name") ~= "m_name" do c = c:call("get_Next") end
        out[i] = c and safe(c.call, c, "get_Message") or "?"
    end
    return out
end
local function count_coop(t) local n = 0 for _, x in ipairs(t) do if x == "Co-op" then n = n + 1 end end return n end
local function addrs() local t = {} for i = 0, l:call("get_Count") - 1 do t[#t + 1] = l:call("get_Item", i):get_address() end return t end
if type(coop8_gamemenu_open) ~= "function" then return "TGM " .. stage .. " FAIL: coop8_gamemenu missing" end
local bad = {}
if stage == 1 then
    m:call("setupScrollList")
    local t1 = texts()
    if l:call("get_Count") ~= 7 or sl:call("get_ItemCount") ~= 7 then bad[#bad + 1] = "list " .. l:call("get_Count") .. " rows " .. sl:call("get_ItemCount") .. " (want 7, 7)" end
    if t1[7] ~= "Co-op" or count_coop(t1) ~= 1 then bad[#bad + 1] = "row 7 '" .. tostring(t1[7]) .. "', Co-op rows " .. count_coop(t1) end
    m:call("setupScrollList") m:call("setupScrollList")          -- the game sets the list up again (RF1)
    local t2 = texts()
    if l:call("get_Count") ~= 7 or count_coop(t2) ~= 1 then bad[#bad + 1] = "after 2 more setups: list " .. l:call("get_Count") .. ", Co-op rows " .. count_coop(t2) end
    TGM = { game = addrs() }
    table.remove(TGM.game)                                        -- the game's own 6 (not our Co-op entry)
    if not coop8_gamemenu_open("main", { title = "T", lines = { { label = "A", hint = "hint A" }, { label = "B", value = "on" } } }) then
        bad[#bad + 1] = "open failed"
    end
elseif stage == 2 then
    local t = texts()
    if coop8_gamemenu_state("main") ~= "page" then bad[#bad + 1] = "state " .. tostring(coop8_gamemenu_state("main")) end
    if sl:call("get_ItemCount") ~= 2 or t[1] ~= "A" or t[2] ~= "B: on" then bad[#bad + 1] = "rows " .. sl:call("get_ItemCount") .. ": " .. table.concat(t, " | ") end
    coop8_gamemenu_back("main")
else
    local t = texts()
    local now = addrs()
    if coop8_gamemenu_state("main") ~= "game" then bad[#bad + 1] = "state " .. tostring(coop8_gamemenu_state("main")) end
    if l:call("get_Count") ~= 7 or count_coop(t) ~= 1 or t[7] ~= "Co-op" then bad[#bad + 1] = "list " .. l:call("get_Count") .. " rows: " .. table.concat(t, " | ") end
    for i, a in ipairs(TGM and TGM.game or {}) do if now[i] ~= a then bad[#bad + 1] = "entry " .. i .. " not the game's own" break end end
end
return "TGM " .. stage .. " " .. (#bad == 0 and "PASS" or ("FAIL: " .. table.concat(bad, "; ")))
