GHOST_DRAW = false
-- Hide (GHOST_DRAW=false) or show every coop8_friend* object; returns how many.
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local n = 0
for _, name in ipairs({ "coop8_friend", "coop8_friend_Legs", "coop8_friend_HandR", "coop8_friend_HandL", "coop8_friend_Face", "coop8_friend_Hair" }) do
    local go = scene:call("findGameObject(System.String)", name)
    if go then go:call("set_DrawSelf", GHOST_DRAW) n = n + 1 end
end
return "set draw=" .. tostring(GHOST_DRAW) .. " on " .. n
