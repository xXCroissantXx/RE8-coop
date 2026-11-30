-- t_gamemenu_stress.lua (bot test, plan Task 2): many page opens / backs (1 to 7 lines) and list rebuilds by the
-- game's setupScrollList at the main menu; after each back the game's own entries are the same objects in the same
-- order and the Co-op line is there exactly once (under Continue since 2026-11-29), its row has exactly one mouse click
-- zone and the list isn't left scrolled. Result in TGS_RUN.result after GMS_CYCLES (default 150) cycles. Each run's
-- frame callback serves its own run only (a run started again leaves the earlier callbacks idle).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local function menu()
    local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local go = sc:call("findGameObject(System.String)", "GUIMainMenu")
    return go and go:call("getComponent(System.Type)", sdk.typeof("app.GUIMainMenu"))
end
local m0 = menu()
if not m0 then return "SKIP: not at the main menu" end
local l0 = m0:get_field("selectMenuList")
local coop = coop8_gamemenu_data.main.coop_index
local game = {}
for i = 0, l0:call("get_Count") - 1 do
    if i ~= coop then game[#game + 1] = l0:call("get_Item", i):get_address() end      -- all but Co-op
end
-- the zones for the Co-op row's control (exactly one wanted) and the zones in all
local function zones(m)
    local units = m:call("get_mouseHitController"):get_field("<units>k__BackingField")
    local ctl = m:call("get_scrollList"):call("get_Items"):get_elements()[coop + 1]
    local mine, n = 0, units:call("get_Count")
    for i = 0, n - 1 do
        local c = units:call("get_Item", i):call("get_control")
        if c and c:get_address() == ctl:get_address() then mine = mine + 1 end
    end
    return mine, n
end
TGS = { cycles = 0, want = GMS_CYCLES or 150, frame = 0, step = 0, bad = nil, result = nil, game = game }
local mine = TGS
TGS_RUN = mine
re.on_frame(function()
    local G = mine
    if TGS_RUN ~= mine or G.result then return end
    local ok, err = pcall(function()
        G.frame = G.frame + 1
        if G.frame % 3 ~= 0 then return end
        local m = menu()
        if not m then G.result = "TGS FAIL: the main menu went away" return end
        if G.step == 0 then
            local n = (G.cycles % 7) + 1
            local lines = {}
            for k = 1, n do lines[k] = { label = "L" .. k } end
            coop8_gamemenu_open("main", { title = "S", lines = lines })
            G.step = 1
        elseif G.step == 1 then
            coop8_gamemenu_back("main")
            G.step = 2
        elseif G.step == 2 then
            if G.cycles % 5 == 0 then m:call("setupScrollList") end
            G.step = 3                     -- (the zones are checked a step later: they are set up again on update)
        else
            local l = m:get_field("selectMenuList")
            local n = l:call("get_Count")
            if n ~= #G.game + 1 then G.bad = "cycle " .. G.cycles .. ": list " .. n end
            local k = 0
            for i = 0, n - 1 do
                if i ~= coop then
                    k = k + 1
                    if l:call("get_Item", i):get_address() ~= G.game[k] then G.bad = "cycle " .. G.cycles .. ": entry " .. i .. " changed" break end
                end
            end
            local scroll = m:call("get_scrollList"):call("get_ScrollIndex")
            if scroll ~= 0 then G.bad = "cycle " .. G.cycles .. ": list scrolled by " .. tostring(scroll) end
            local okz, a, b = pcall(zones, m)      -- (the rows' array now and then answers without get_elements: next cycle)
            G.z = okz and { a, b } or nil
            if G.z and G.z[1] ~= 1 then G.bad = "cycle " .. G.cycles .. ": " .. G.z[1] .. " zones for the Co-op row (" .. G.z[2] .. " in all)" end
            G.cycles = G.cycles + 1
            G.step = 0
            if G.bad then G.result = "TGS FAIL: " .. G.bad
            elseif G.cycles >= G.want then G.result = "TGS PASS: " .. G.cycles .. " cycles, the game's " .. #G.game .. " entries kept, one click zone (" .. tostring(G.z and G.z[2]) .. " in all), unscrolled, game alive" end
        end
    end)
    if not ok then G.result = "TGS FAIL: error " .. tostring(err) end
end)
return "running"
