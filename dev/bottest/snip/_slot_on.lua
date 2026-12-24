-- _slot_on.lua (dev only): the objects whose name fits SLOT_ON and everything above them switched on (a part of the world the story hasn't put in place)
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local n = 0
for _, p in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.ItemUseCheckParam")))) do pcall(function()
    local t = p:call("get_GameObject"):call("get_Transform")
    if not p:call("get_GameObject"):call("get_Name"):find(SLOT_ON) then return end
    for _ = 1, 6 do if not t then break end local g = t:call("get_GameObject") g:call("set_UpdateSelf", true) g:call("set_DrawSelf", true) t = t:call("get_Parent") end
    n = n + 1
end) end
return n
