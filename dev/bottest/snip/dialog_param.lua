-- Read-only: fields of the drawn GUIDialog's currentParameter (message guids resolved to text) and of its
-- DialogTwoButton process, to know what the dialog asks before answering it.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local arr = safe(scene.call, scene, "findComponents(System.Type)", sdk.typeof("app.GUIDialog"))
local dlg
for _, c in ipairs(arr and (safe(arr.get_elements, arr) or {}) or {}) do dlg = c end
if not dlg then return "no dialog" end
local msg_get = sdk.find_type_definition("via.gui.message"):get_method("get(System.Guid)")
local out = {}
local function dump(label, obj, depth)
    if not obj or depth > 2 then return end
    local td = obj:get_type_definition()
    out[#out + 1] = string.rep("  ", depth) .. label .. " : " .. td:get_full_name()
    while td and not td:get_full_name():find("^System%.") do
        for _, f in ipairs(td:get_fields()) do
            if not f:is_static() then
                local v = safe(f.get_data, f, obj)
                local ft = safe(function() return f:get_type():get_full_name() end) or "?"
                local pad = string.rep("  ", depth + 1)
                if ft == "System.Guid" then
                    out[#out + 1] = pad .. f:get_name() .. " = " .. tostring(msg_get and safe(msg_get.call, msg_get, nil, v))
                elseif type(v) ~= "userdata" then
                    out[#out + 1] = pad .. f:get_name() .. " = " .. tostring(v)
                elseif ft == "System.String" then
                    out[#out + 1] = pad .. f:get_name() .. " = " .. tostring(safe(v.call, v, "ToString"))
                elseif v and (ft:find("Parameter") or ft:find("Button") or ft:find("Message")) then
                    dump(f:get_name(), v, depth + 1)
                else
                    out[#out + 1] = pad .. f:get_name() .. " : " .. ft
                end
            end
        end
        td = td:get_parent_type()
    end
end
dump("currentParameter", safe(dlg.call, dlg, "get_currentParameter"), 0)
dump("process", safe(dlg.call, dlg, "get_process"), 0)
return table.concat(out, "\n")
