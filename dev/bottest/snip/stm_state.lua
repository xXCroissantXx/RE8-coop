-- Read-only: SceneTransitionManager's plain fields and zero-arg getters (step numbers, flags), and the dialog's
-- result / isClosed, to see what the load is waiting on.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local out = {}
local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
local td = stm:get_type_definition()
for _, f in ipairs(td:get_fields()) do
    if not f:is_static() then
        local v = safe(f.get_data, f, stm)
        if type(v) ~= "userdata" then out[#out + 1] = "field " .. f:get_name() .. " = " .. tostring(v) end
    end
end
for _, m in ipairs(td:get_methods()) do
    local n = m:get_name()
    if (n:find("^get_") or n:find("^is") or n:find("^check")) and m:get_num_params() == 0 and not m:is_static() then
        local v = safe(m.call, m, stm)
        if type(v) ~= "userdata" then out[#out + 1] = n .. " = " .. tostring(v) end
    end
end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local arr = safe(scene.call, scene, "findComponents(System.Type)", sdk.typeof("app.GUIDialog"))
for _, c in ipairs(arr and (safe(arr.get_elements, arr) or {}) or {}) do
    local p = safe(c.call, c, "get_currentParameter")
    out[#out + 1] = "dialog: isClosed=" .. tostring(p and safe(p.get_field, p, "<isClosed>k__BackingField")) ..
        " result=" .. tostring(p and safe(function() return p:get_field("<result>k__BackingField") end))
end
return table.concat(out, "\n")
