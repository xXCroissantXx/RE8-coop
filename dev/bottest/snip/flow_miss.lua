-- flow_miss.lua (dev): every frame, the steps of the story flows' reading one by one; counts which comes back empty, and why
FM = { run = (FM and FM.run or 0) + 1, n = 0, miss = {}, log = {} }
local S, RUN = FM, FM.run
local TD, SM = sdk.find_type_definition("via.SceneManager"), nil
local function note(what, detail)
    S.miss[what] = (S.miss[what] or 0) + 1
    if #S.log < 25 then S.log[#S.log + 1] = S.n .. " " .. what .. ": " .. tostring(detail):sub(1, 160) end
end
local function one()
    local sm = sdk.get_native_singleton("via.SceneManager")
    if not sm then return note("scene manager", "nil") end
    local ok, scene = pcall(sdk.call_native_func, sm, TD, "get_CurrentScene")
    if not ok or not scene then return note("scene", scene) end
    local ok2, arr = pcall(scene.call, scene, "findComponents(System.Type)", sdk.typeof("app.LevelFlowController"))
    if not ok2 or not arr then return note("findComponents", ok2 and "nil" or arr) end
    local ok3, el = pcall(arr.get_elements, arr)
    if not ok3 or not el then return note("get_elements", el) end
    if #el == 0 then return note("no controllers", 0) end
    for _, c in ipairs(el) do
        local okg, go = pcall(c.call, c, "get_GameObject")
        if not okg or not go then note("get_GameObject", go) end
        local okn, name = pcall(function() return go:call("get_Name") end)
        if not okn or not name then note("get_Name", name) end
        local okb, bt = pcall(c.get_field, c, "FSM")
        if not okb or not bt then note("FSM", bt) else
            local okc, node = pcall(bt.call, bt, "getCurrentNodeName", 0)
            if not okc or not node or node == "" then note("node name", tostring(name) .. " " .. tostring(node)) end
        end
    end
    S.seen = #el
end
re.on_frame(function()
    if FM ~= S or S.run ~= RUN or S.stop then return end
    S.n = S.n + 1
    for _ = 1, 4 do one() end
end)
return "measuring"
