-- Answer the open two-button dialog with button 1 (Yes): invoke its parameter's button1Handler (System.Action),
-- then finish() the dialog process, as a press would. Reports the transition's load flags right after.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local arr = safe(scene.call, scene, "findComponents(System.Type)", sdk.typeof("app.GUIDialog"))
local dlg
for _, c in ipairs(arr and (safe(arr.get_elements, arr) or {}) or {}) do dlg = c end
if not dlg then return "no dialog" end
local out = {}
local p = dlg:call("get_currentParameter")
local h = p and p:get_field("<button1Handler>k__BackingField")
out[#out + 1] = "button1Handler=" .. tostring(h)
if h then local ok, err = pcall(h.call, h, "Invoke") out[#out + 1] = "Invoke ok=" .. tostring(ok) .. (ok and "" or (" " .. tostring(err))) end
local proc = safe(dlg.call, dlg, "get_process")
if proc then out[#out + 1] = "finish ok=" .. tostring(pcall(proc.call, proc, "finish")) end
local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
out[#out + 1] = "MainLoopNo=" .. tostring(stm:get_field("MainLoopNo")) .. " endLoadData_=" .. tostring(stm:get_field("endLoadData_"))
return table.concat(out, "\n")
