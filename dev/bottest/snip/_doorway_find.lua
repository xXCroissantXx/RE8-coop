-- _doorway_find.lua (dev only): DWF_FROM, DWF_N: that many of the chapter's unloaded story folders are loaded (left loaded); the doorways there now
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local ch = tostring(coop8_current_chapter())
if not DWF_LIST then
    DWF_LIST = {}
    local function walk(f, d)
        if not f or d > 9 then return end
        local p = tostring(f:call("get_Path"))
        if p:find("_Env") or p:find("Terrain") or p:find("Enemy") or p:find("_Sound") or p:find("Light") then return end
        local ok, act = pcall(f.call, f, "get_Active")
        if ok and act == false and p:find("_Level/") then DWF_LIST[#DWF_LIST + 1] = { p = p, f = f:add_ref() } end
        local c, g = f:call("get_Child"), 0
        while c and g < 400 do g = g + 1 walk(c, d + 1) c = c:call("get_Next") end
    end
    walk(scene:call("findFolder(System.String)", ch), 0)
end
for i = DWF_FROM, math.min(#DWF_LIST, DWF_FROM + DWF_N - 1) do pcall(DWF_LIST[i].f.call, DWF_LIST[i].f, "activate()") end
local out = { ch .. " " .. #DWF_LIST }
for _, tn in ipairs({ "app.RequestChapterJumpActionParam", "app.InGameChapterJumpTrg" }) do
    for _, c in ipairs(coop8_elements(scene:call("findComponents(System.Type)", sdk.typeof(tn)))) do
        local g = c:call("get_GameObject") local p = g:call("get_Transform"):call("get_Position") local fs_ = {}
        for _, f in ipairs(c:get_type_definition():get_fields()) do local ok, v = pcall(f.get_data, f, c) if ok and not f:is_static() and type(v) ~= "userdata" then fs_[#fs_ + 1] = f:get_name() .. "=" .. tostring(v) end end
        out[#out + 1] = string.format("TRG %s %.2f %.2f %.2f %s %s", g:call("get_Name"), p.x, p.y, p.z, tostring(g:call("get_Folder"):call("get_Path")), table.concat(fs_, " "))
    end
end
return table.concat(out, "\n")
