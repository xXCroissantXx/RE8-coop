-- Answer the open dialog by its result: <result> = app.GUIDialogResult.Button1 (Yes), <isClosed> = true.
-- (DLG_BUTTON may be set first: "Button1" / "Button2" / "Cancel".)
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local want = DLG_BUTTON or "Button1"
local val = sdk.find_type_definition("app.GUIDialogResult"):get_field(want):get_data(nil)
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local arr = safe(scene.call, scene, "findComponents(System.Type)", sdk.typeof("app.GUIDialog"))
local out = {}
for _, c in ipairs(arr and (safe(arr.get_elements, arr) or {}) or {}) do
    local p = c:call("get_currentParameter")
    if p and p:get_field("<isClosed>k__BackingField") == false then
        out[#out + 1] = "set result ok=" .. tostring(pcall(p.set_field, p, "<result>k__BackingField", val))
        out[#out + 1] = "set isClosed ok=" .. tostring(pcall(p.set_field, p, "<isClosed>k__BackingField", true))
    end
end
return #out > 0 and table.concat(out, " ") or "no open dialog"