-- Which app.GUI* behaviours are in the scene and drawn (menus, dialogs). Read-only.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local arr = safe(scene.call, scene, "findComponents(System.Type)", sdk.typeof("via.Behavior"))
local out, seen = {}, {}
for _, c in ipairs(arr and (safe(arr.get_elements, arr) or {}) or {}) do
    local t = safe(function() return c:get_type_definition():get_full_name() end) or ""
    if t:find("^app%.GUI") then
        local go = safe(c.call, c, "get_GameObject")
        local drawn = go and safe(go.call, go, "get_DrawSelf")
        local key = t .. "@" .. tostring(go and safe(go.call, go, "get_Name"))
        if drawn and not seen[key] then seen[key] = true out[#out + 1] = key end
    end
end
table.sort(out)
return #out .. " drawn GUI behaviours:\n" .. table.concat(out, "\n")
