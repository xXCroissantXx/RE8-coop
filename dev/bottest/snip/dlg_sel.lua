-- Read-only: the open two-button dialog's message and selected index (0 = first button).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local arr = safe(scene.call, scene, "findComponents(System.Type)", sdk.typeof("app.GUIDialog"))
local dlg
for _, c in ipairs(arr and (safe(arr.get_elements, arr) or {}) or {}) do dlg = c end
if not dlg then return "no dialog" end
local go = dlg:call("get_GameObject")
local proc = safe(dlg.call, dlg, "get_process")
local msg_get = sdk.find_type_definition("via.gui.message"):get_method("get(System.Guid)")
local m = proc and safe(proc.call, proc, "get_msgID")
return string.format("drawn=%s msg=%s selected=%s presses=%s", tostring(go:call("get_DrawSelf")),
    tostring(m and safe(msg_get.call, msg_get, nil, m)), tostring(proc and safe(proc.call, proc, "get_selectedIndex")),
    tostring(_G.VPAD and _G.VPAD.presses))
