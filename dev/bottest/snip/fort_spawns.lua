-- fort_spawns.lua (dev, read-only): the fort's enemy spawn points in this game: folder, place, on/off, has it an enemy out
local o = {}
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
for _, t in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("via.Transform")))) do
    local g = t:call("get_GameObject")
    local n = g:call("get_Name")
    if n:find("^em%d") and not n:find("_p%d") then
        local path = tostring(g:call("get_Folder") and g:call("get_Folder"):call("get_Path"))
        local p = t:call("get_Position")
        if path:find("BranchCastle") or (p.x > 135 and p.x < 200 and p.z < 60 and p.z > -90 and p.y > -40) then
            local cs = {}
            for _, c in ipairs(coop8_elements(g:call("get_Components"))) do local m = c:get_type_definition():get_name() if m:find("Spawn") then cs[#cs + 1] = m end end
            o[#o + 1] = string.format("%-34s %7.1f %6.1f %7.1f upd=%s draw=%s %s %s", n, p.x, p.y, p.z, tostring(g:call("get_UpdateSelf")), tostring(g:call("get_DrawSelf")), path:match("[^/]+$"), table.concat(cs, ","))
        end
    end
end
table.sort(o)
return table.concat(o, "\n")
