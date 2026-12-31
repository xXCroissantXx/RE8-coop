-- _near_trees.lua (dev only): every tree within NEAR_R m of NEAR_X,NEAR_Y,NEAR_Z: name@place=node
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local o = {}
for _, tn in ipairs({ "via.behaviortree.BehaviorTree", "via.motion.MotionFsm2" }) do
for _, bt in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof(tn)))) do pcall(function()
    local g = bt:call("get_GameObject") local p = g:call("get_Transform"):call("get_Position")
    if bt:get_type_definition():get_full_name() ~= tn or (p.x - NEAR_X) ^ 2 + (p.y - NEAR_Y) ^ 2 + (p.z - NEAR_Z) ^ 2 > NEAR_R ^ 2 then return end
    if (bt:call("getTreeCount") or 0) == 0 then return end
    o[#o + 1] = string.format("%s%s@%.1f,%.1f,%.1f=%s", g:call("get_Name"), tn:find("Motion") and "~" or "", p.x, p.y, p.z, tostring(bt:call("getCurrentNodeName", 0)))
end) end end
table.sort(o)
return table.concat(o, "\n")
