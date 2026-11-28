-- Read-only: app.GUIDialogResult's named values (V numbers) and the open dialog's current result value.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local td = sdk.find_type_definition("app.GUIDialogResult")
local out = {}
for _, f in ipairs(td:get_fields()) do
    if f:is_static() then
        local v = safe(f.get_data, f, nil)
        if type(v) == "userdata" then out[#out + 1] = f:get_name() .. "=V" .. tostring(safe(v.get_field, v, "V")) end
    end
end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local arr = safe(scene.call, scene, "findComponents(System.Type)", sdk.typeof("app.GUIDialog"))
for _, c in ipairs(arr and (safe(arr.get_elements, arr) or {}) or {}) do
    local p = c:call("get_currentParameter")
    local r = p and p:get_field("<result>k__BackingField")
    out[#out + 1] = "open dialog result=V" .. tostring(r and safe(r.get_field, r, "V")) .. " isClosed=" .. tostring(p and p:get_field("<isClosed>k__BackingField"))
end
return table.concat(out, " ")