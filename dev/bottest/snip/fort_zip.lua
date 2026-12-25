local o = {}
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
for _, t in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("via.Transform")))) do pcall(function()
    local g = t:call("get_GameObject") local n = g:call("get_Name")
    if n:lower():find("zip") then local p = t:call("get_Position") local cs = {}
        for _, c in ipairs(coop8_elements(g:call("get_Components"))) do cs[#cs + 1] = c:get_type_definition():get_name() end
        local par = t:call("get_Parent")
        o[#o + 1] = string.format("%s <%s @%.1f,%.1f,%.1f upd=%s draw=%s %s", n, par and par:call("get_GameObject"):call("get_Name") or "-", p.x, p.y, p.z, tostring(g:call("get_UpdateSelf")), tostring(g:call("get_DrawSelf")), table.concat(cs, ",")) end
end) end
table.sort(o) return table.concat(o, "\n")
