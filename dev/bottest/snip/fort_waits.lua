-- fort_waits.lua (dev, read-only): what each step of the fort's strand waits for: the props whose state it checks and what they are in now, the enemies it counts
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local out = {}
local function where(g) if not g then return "nil" end local ok, p = pcall(function() return g:call("get_Transform"):call("get_Position") end)
    return tostring(g:call("get_Name")) .. (ok and string.format("@%.1f,%.1f,%.1f", p.x, p.y, p.z) or "") end
local function show(v, d)
    if type(v) ~= "userdata" then return tostring(v) end
    local ok, td = pcall(v.get_type_definition, v) if not ok or not td then return "?" end
    local n = td:get_full_name()
    if n == "via.GameObject" then
        local bt = v:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
        return where(v) .. (bt and " now:" .. tostring(select(2, pcall(bt.call, bt, "getCurrentNodeName", 0))) or "")
    end
    if n == "via.GameObjectRef" then local g = select(2, pcall(v.call, v, "get_Target")) return type(g) == "userdata" and show(g, d) or "ref nil" end
    if n == "System.Guid" then return tostring(v:call("ToString")) end
    if d <= 0 then return n end
    if n:find("List`1") then local o, c = {}, v:call("get_Count") for i = 0, math.min(c, 40) - 1 do o[#o + 1] = "[" .. i .. "]" .. show(v:call("get_Item", i), d - 1) end return table.concat(o, " ") end
    if n:find("%[%]") then local o = {} for i, x in ipairs(coop8_elements(v)) do o[#o + 1] = "[" .. i .. "]" .. show(x, d - 1) end return table.concat(o, " ") end
    local o = {}
    for _, f in ipairs(td:get_fields()) do if not f:is_static() then local ok2, x = pcall(f.get_data, f, v) if ok2 and x ~= nil then o[#o + 1] = f:get_name():gsub("<(.-)>k__BackingField", "%1") .. "=" .. show(x, d - 1) end end end
    return n:match("[%w_`]+$") .. "{" .. table.concat(o, ",") .. "}"
end
for _, tn in ipairs({ "app.RegisterFsmStateCheck", "app.FsmStateCountParameter", "app.EnemyDeadCheckParam" }) do
    for _, c in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof(tn)))) do
        local g = c:call("get_GameObject")
        local path = tostring(g:call("get_Folder"):call("get_Path"))
        if path:find(FW_PAT or "BranchCastle") or path:find("Forest") then
            out[#out + 1] = path:match("[^/]*/[^/]*$") .. " " .. g:call("get_Name") .. " update=" .. tostring(g:call("get_UpdateSelf")) .. " " .. tn:match("%w+$")
            for _, f in ipairs(c:get_type_definition():get_fields()) do if not f:is_static() then
                local ok, v = pcall(f.get_data, f, c) if ok and v ~= nil then out[#out + 1] = "    " .. f:get_name() .. " " .. show(v, 4):sub(1, 700) end end end
        end
    end
end
return table.concat(out, "\n")
