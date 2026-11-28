GUI_TYPE = "app.GUIMainMenu" GUI_METHOD = "onContinue"
-- Call one no-argument method on every drawn component of a GUI type. The runner prepends
--   GUI_TYPE = "app.GUIMainMenu"  GUI_METHOD = "onContinue"
-- Only for the game's own menu handlers (what pressing the menu entry runs).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local arr = safe(scene.call, scene, "findComponents(System.Type)", sdk.typeof(GUI_TYPE))
local out = {}
for _, c in ipairs(arr and (safe(arr.get_elements, arr) or {}) or {}) do
    local go = safe(c.call, c, "get_GameObject")
    local ok, err = pcall(c.call, c, GUI_METHOD)
    out[#out + 1] = string.format("%s on %s (drawn=%s): ok=%s %s", GUI_METHOD, tostring(go and safe(go.call, go, "get_Name")),
        tostring(go and safe(go.call, go, "get_DrawSelf")), tostring(ok), ok and "" or tostring(err))
end
if #out == 0 then return "no " .. GUI_TYPE .. " in the scene" end
return table.concat(out, "\n")
