-- dev only, read-only: the fields (2 levels) of components CF_TYPES on object CF_OBJ (first object of that name)
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local go = scene:call("findGameObject(System.String)", CF_OBJ)
if not go then return "no " .. tostring(CF_OBJ) end
local function show(v)
    if v == nil then return "nil" end
    if type(v) == "userdata" then
        local ok, td = pcall(function() return v:get_type_definition() end)
        if ok and td then
            local s = safe(v.call, v, "ToString")
            return td:get_full_name() .. (s and (" " .. tostring(s)) or "")
        end
    end
    return tostring(v)
end
local out = {}
local function dump(obj, depth, pre)
    local td = obj:get_type_definition()
    while td do
        local fn = td:get_full_name()
        if fn == "via.Component" or fn == "System.Object" or fn == "via.UserData" or fn == "System.ValueType" then break end
        for _, f in ipairs(td:get_fields()) do
            if not f:is_static() then
                local v = safe(f.get_data, f, obj)
                out[#out + 1] = pre .. td:get_name() .. "." .. f:get_name() .. " = " .. show(v)
                if depth > 0 and type(v) == "userdata" then
                    local ok, vtd = pcall(function() return v:get_type_definition() end)
                    if ok and vtd and not vtd:get_full_name():find("^via%.") and not vtd:get_full_name():find("^System%.String") then
                        local n = safe(v.call, v, "get_Count")
                        if n then
                            for i = 0, math.min(n, 8) - 1 do
                                local e = safe(v.call, v, "get_Item", i)
                                out[#out + 1] = pre .. "    [" .. i .. "] " .. show(e)
                                if e and type(e) == "userdata" then dump(e, depth - 1, pre .. "      ") end
                            end
                        else dump(v, depth - 1, pre .. "    ") end
                    end
                end
            end
        end
        td = td:get_parent_type()
    end
end
for _, tn in ipairs(CF_TYPES) do
    local c = safe(go.call, go, "getComponent(System.Type)", sdk.typeof(tn))
    out[#out + 1] = "== " .. tn .. (c and "" or " (none)")
    if c then dump(c, 2, "  ") end
end
return table.concat(out, "\n")
