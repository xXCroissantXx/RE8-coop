FOLDER = "c02_1_Main_1500"
-- Read-only: FOLDER: the named states each tree in the folder checks or sets (app.FsmStateManager.FsmStateData).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local function dumpobj(d)
    local tgt = safe(d.get_field, d, "Target") or safe(function() return d:get_field("TargetObj"):call("get_Target") end)
    local bt = safe(d.get_field, d, "BT") or (tgt and safe(tgt.call, tgt, "getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree")))
    local sid = safe(d.get_field, d, "StateID")
    local want
    for _, f in ipairs(sid and sid:get_type_definition():get_fields() or {}) do
        local v = safe(f.get_data, f, sid)
        want = (want and want .. " " or "") .. f:get_name() .. "=" .. tostring(v)
    end
    local cur = bt and safe(bt.call, bt, "getCurrentNodeName", safe(d.get_field, d, "TreeID") or 0)
    local wantname
    if bt and sid then
        local id = safe(sid.get_field, sid, "_ID") or safe(sid.get_field, sid, "ID") or safe(sid.get_field, sid, "id")
        for _, n in ipairs(safe(function() return bt:get_tree(0):get_tree_object():get_nodes() end) or {}) do
            if id and n:get_id() == id then wantname = n:get_full_name() end
        end
        local names = {}
        for _, n in ipairs(safe(function() return bt:get_tree(0):get_tree_object():get_nodes() end) or {}) do names[#names + 1] = n:get_full_name() end
        wantname = (wantname or "?") .. " of {" .. table.concat(names, ","):sub(1, 120) .. "}"
    end
    local p = tgt and safe(function() return tgt:call("get_Transform"):call("get_Position") end)
    return "target=" .. tostring(tgt and safe(tgt.call, tgt, "get_Name")) .. (p and string.format("@%.1f,%.1f,%.1f", p.x, p.y, p.z) or "") .. " now=" .. tostring(cur) .. " want(" .. tostring(want) .. ")=" .. tostring(wantname)
        .. " finish=" .. tostring(safe(d.get_field, d, "isFinish"))
end
local out = {}
for _, tn in ipairs({ "app.RegisterFsmStateCheck", "app.RegisterFsmStateSet" }) do
    for _, c in ipairs(B.find_all(tn)) do
        local go = c:call("get_GameObject")
        local f = safe(go.call, go, "get_Folder")
        local path = f and safe(f.call, f, "get_Path") or ""
        if path:find(FOLDER) then
            local list = safe(c.get_field, c, "parameter")
            local n = list and safe(list.call, list, "get_Count") or 0
            for i = 0, n - 1 do
                local d = list:call("get_Item", i)
                out[#out + 1] = (tn:gsub("app.RegisterFsmState", "")) .. " " .. go:call("get_Name") .. " [" .. path:match("[^/]+$") .. "] " .. dumpobj(d)
            end
        end
    end
end
return table.concat(out, string.char(10))
