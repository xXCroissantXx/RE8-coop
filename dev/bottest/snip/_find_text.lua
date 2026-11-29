-- _find_text.lua (dev probe): every via.gui.Text in the scene's GUIs whose message contains FT_WANT (default
-- "settings"), with its GUI's GameObject and path, and the app.* components on that GameObject. Read-only.
-- Writes reframework/data/coop8_find_text.txt.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local want = (FT_WANT or "settings"):lower()
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local guis = scene:call("findComponents(System.Type)", sdk.typeof("via.gui.GUI")):get_elements()
local out = { "GUIs: " .. #guis }
local function walk(ctrl, depth, path, goname)
    local c = safe(ctrl.call, ctrl, "get_Child")
    while c and depth < 14 do
        local nm = safe(c.call, c, "get_Name") or "?"
        local tn = safe(function() return c:get_type_definition():get_full_name() end) or "?"
        if tn == "via.gui.Text" then
            local msg = safe(c.call, c, "get_Message")
            if type(msg) == "string" and msg:lower():find(want, 1, true) then
                out[#out + 1] = goname .. " :: " .. path .. "/" .. nm .. " msg=[" .. msg .. "]"
            end
        end
        walk(c, depth + 1, path .. "/" .. nm, goname)
        c = safe(c.call, c, "get_Next")
    end
end
for _, g in ipairs(guis) do
    local go = safe(g.call, g, "get_GameObject")
    local goname = go and safe(go.call, go, "get_Name") or "?"
    local view = safe(g.call, g, "get_View")
    if view then walk(view, 0, "", goname) end
end
for i = 2, #out do
    local goname = out[i]:match("^(.-) ::")
    local go = goname and scene:call("findGameObject(System.String)", goname)
    if go then
        local comps = {}
        local arr = safe(go.call, go, "get_Components")
        for _, c in ipairs(arr and safe(arr.get_elements, arr) or {}) do
            local tn = safe(function() return c:get_type_definition():get_full_name() end) or "?"
            if tn:find("^app%.") then comps[#comps + 1] = tn end
        end
        out[i] = out[i] .. "  [" .. table.concat(comps, ",") .. "]"
    end
end
fs.write("coop8_find_text.txt", table.concat(out, "\n"))
return table.concat(out, "\n")
