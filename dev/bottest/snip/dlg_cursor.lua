-- Read-only: the open dialog's scrollList (via.gui.ScrollList) zero-arg getters, to find the real cursor index.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local arr = safe(scene.call, scene, "findComponents(System.Type)", sdk.typeof("app.GUIDialog"))
local dlg
for _, c in ipairs(arr and (safe(arr.get_elements, arr) or {}) or {}) do dlg = c end
if not dlg then return "no dialog" end
local proc = dlg:call("get_process")
local sl = proc and safe(proc.call, proc, "get_scrollList")
if not sl then return "no scrollList" end
local out = { "proc.selectedIndex=" .. tostring(safe(proc.call, proc, "get_selectedIndex")) }
for _, m in ipairs(sl:get_type_definition():get_methods()) do
    local n = m:get_name()
    if (n:find("^get_") or n:find("^is")) and m:get_num_params() == 0 and (n:find("Select") or n:find("Index") or n:find("Focus") or n:find("Count")) then
        local v = safe(m.call, m, sl)
        if type(v) ~= "userdata" then out[#out + 1] = n .. "=" .. tostring(v) end
    end
end
return table.concat(out, " ")