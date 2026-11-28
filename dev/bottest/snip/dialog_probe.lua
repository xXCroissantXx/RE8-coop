-- Read-only: the drawn app.GUIDialog's fields (plain values, strings, guids) and its zero-arg get_/is methods,
-- to see what it asks and which choices it has. Messages are guids: also tries via.gui.message.get(guid).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local arr = safe(scene.call, scene, "findComponents(System.Type)", sdk.typeof("app.GUIDialog"))
local dlg
for _, c in ipairs(arr and (safe(arr.get_elements, arr) or {}) or {}) do dlg = c end
if not dlg then return "no dialog" end
local msg_get = sdk.find_type_definition("via.gui.message"):get_method("get(System.Guid)")
local out = {}
local function show(name, v)
    if v == nil then return end
    local t = type(v)
    if t == "userdata" then
        local tn = safe(function() return v:get_type_definition():get_full_name() end) or "?"
        if tn == "System.Guid" or tn:find("Guid") then
            local txt = msg_get and safe(msg_get.call, msg_get, nil, v)
            out[#out + 1] = name .. " (guid) = " .. tostring(txt)
        elseif tn == "System.String" then out[#out + 1] = name .. " = " .. tostring(safe(v.call, v, "ToString"))
        else out[#out + 1] = name .. " : " .. tn end
    else
        out[#out + 1] = name .. " = " .. tostring(v)
    end
end
local td = dlg:get_type_definition()
while td and td:get_full_name() ~= "via.Behavior" do
    for _, f in ipairs(td:get_fields()) do if not f:is_static() then show("field " .. f:get_name(), safe(f.get_data, f, dlg)) end end
    for _, m in ipairs(td:get_methods()) do
        local n = m:get_name()
        if (n:find("^get_") or n:find("^is")) and m:get_num_params() == 0 and not m:is_static() then show(n, safe(m.call, m, dlg)) end
    end
    td = td:get_parent_type()
end
return table.concat(out, "\n")
