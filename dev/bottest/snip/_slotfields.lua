-- dev only, read-only: fields of components SF_TYPES on crest slot SF_SLOT's ItemUseCheck (crest gate)
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local gate = scene:call("findGameObject(System.String)", "sm80_075_TempleGate_00_3KeyLock")
local slot
local ch = gate:call("get_Transform"):call("get_Child")
while ch do
    local g = ch:call("get_GameObject")
    if g:call("get_Name") == "CheckTemplateGate_ItemPos" .. SF_SLOT then
        local gc = g:call("get_Transform"):call("get_Child")
        while gc do local gg = gc:call("get_GameObject") if gg:call("get_Name") == "ItemUseCheck" then slot = gg end gc = gc:call("get_Next") end
    end
    ch = ch:call("get_Next")
end
local function show(v)
    if v == nil then return "nil" end
    if type(v) == "userdata" then
        local ok, td = pcall(function() return v:get_type_definition() end)
        if ok and td then local s = safe(v.call, v, "ToString") return td:get_full_name() .. (s and (" " .. tostring(s)) or "") end
    end
    return tostring(v)
end
local out = {}
local function dump(obj, depth, pre)
    local td = obj:get_type_definition()
    while td do
        local fn = td:get_full_name()
        if fn == "via.Component" or fn == "System.Object" or fn == "System.ValueType" then break end
        for _, f in ipairs(td:get_fields()) do
            if not f:is_static() then
                local v = safe(f.get_data, f, obj)
                out[#out + 1] = pre .. f:get_name() .. " = " .. show(v)
                if depth > 0 and type(v) == "userdata" then
                    local ok, vtd = pcall(function() return v:get_type_definition() end)
                    if ok and vtd and not vtd:get_full_name():find("^via%.") and not vtd:get_full_name():find("^System%.String") and not vtd:get_full_name():find("ObjectName") then
                        local n = safe(v.call, v, "get_Count")
                        if n then for i = 0, math.min(n, 6) - 1 do local e = safe(v.call, v, "get_Item", i) out[#out + 1] = pre .. "  [" .. i .. "] " .. show(e) if e and type(e) == "userdata" then dump(e, depth - 1, pre .. "    ") end end
                        else dump(v, depth - 1, pre .. "  ") end
                    end
                end
            end
        end
        td = td:get_parent_type()
    end
end
for _, tn in ipairs(SF_TYPES) do
    local c = safe(slot.call, slot, "getComponent(System.Type)", sdk.typeof(tn))
    out[#out + 1] = "== " .. tn .. (c and "" or " (none)")
    if c then dump(c, 2, "  ") end
end
return table.concat(out, "\n")
