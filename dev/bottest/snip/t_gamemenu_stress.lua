-- t_gamemenu_stress.lua (bot test, plan Task 2): many page opens / backs (1 to 7 lines) and list rebuilds by the
-- game's setupScrollList at the main menu; after each back the game's own entries are the same objects in the same
-- order and the Co-op line is there exactly once. Result in GMS.result after GMS_CYCLES (default 150) cycles.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local function menu()
    local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local go = sc:call("findGameObject(System.String)", "GUIMainMenu")
    return go and go:call("getComponent(System.Type)", sdk.typeof("app.GUIMainMenu"))
end
local m0 = menu()
if not m0 then return "SKIP: not at the main menu" end
local l0 = m0:get_field("selectMenuList")
local game = {}
for i = 0, l0:call("get_Count") - 2 do game[#game + 1] = l0:call("get_Item", i):get_address() end   -- all but Co-op
GMS = { cycles = 0, want = GMS_CYCLES or 150, frame = 0, step = 0, bad = nil, result = nil, game = game }
re.on_frame(function()
    local G = GMS
    if not G or G.result then return end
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
        else
            if G.cycles % 5 == 0 then m:call("setupScrollList") end
            local l = m:get_field("selectMenuList")
            local n = l:call("get_Count")
            if n ~= #G.game + 1 then G.bad = "cycle " .. G.cycles .. ": list " .. n end
            for i, a in ipairs(G.game) do
                if l:call("get_Item", i - 1):get_address() ~= a then G.bad = "cycle " .. G.cycles .. ": entry " .. i .. " changed" break end
            end
            G.cycles = G.cycles + 1
            G.step = 0
            if G.bad then G.result = "TGS FAIL: " .. G.bad
            elseif G.cycles >= G.want then G.result = "TGS PASS: " .. G.cycles .. " cycles, the game's " .. #G.game .. " entries kept, game alive" end
        end
    end)
    if not ok then G.result = "TGS FAIL: error " .. tostring(err) end
end)
return "running"
