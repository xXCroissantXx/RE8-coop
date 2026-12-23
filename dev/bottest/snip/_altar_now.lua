-- _altar_now.lua (dev only): the altar in Rose's castle on one line: the case, its three mask slots, which presses are open; ALTAR_PRESS = "Shard" / "A" / "B" / "C" presses there first
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local o = {}
local function node(g) return tostring(g:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree")):call("getCurrentNodeName", 0)) end
local case = sc:call("findGameObject(System.String)", "Ch10_PurificationShardCase")
if not case then return "no case" end
for _, c in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.InteractNormal")))) do pcall(function()
    local g = c:call("get_GameObject") local t = g:call("get_Transform"):call("get_Parent") if not t then return end
    local pn = t:call("get_GameObject"):call("get_Name")
    local k = g:call("get_Name") == "InteractNormalShard" and "Shard" or pn:match("^CameraTarget_(%u)$")
    if not k then return end
    if ALTAR_PRESS == k then ALTAR_PRESS = nil o[#o + 1] = "pressed " .. k .. " " .. tostring(pcall(c.call, c, "OnSuccessInteract", B.player())) end
    o[#o + 1] = k .. (g:call("get_DrawSelf") and "+" or "-")
end) end
table.sort(o)
o[#o + 1] = "case=" .. node(case)
for _, m in ipairs({ "sm90_116_MaskA_00", "sm90_117_MaskB_00", "sm90_118_MaskC_00" }) do local g = sc:call("findGameObject(System.String)", m) o[#o + 1] = m:match("Mask%u") .. "=" .. node(g) .. (g:call("get_DrawSelf") and " drawn" or "") end
return table.concat(o, " ")
