local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local root = scene:call("findFolder(System.String)", "c02_6_LevelProps") local o = { tostring(root and root:call("get_Path")) }
local c = root and root:call("get_Child")
while c do local ok, e = true, "" if OPN then ok, e = pcall(c.call, c, "activate(System.Boolean)", true) end o[#o+1] = tostring(c:call("get_Name")) .. " active " .. tostring(c:call("get_Active")) .. " ready " .. tostring(c:call("get_Ready")) .. " " .. tostring(ok) .. tostring(e) c = c:call("get_Next") end
return table.concat(o, "\n")
