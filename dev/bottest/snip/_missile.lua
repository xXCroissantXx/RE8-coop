-- _missile.lua (dev only): MIS_AT = {x,y,z}: our player's laser-guided missile (the game's own, app.LaserPointMissleCore) flown down onto it. MIS_LIST: only what there is
local s = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local l = coop8_elements(s:call("findComponents(System.Type)", sdk.typeof("app.LaserPointMissleCore"))) or {} local o = {}
for i, m in ipairs(l) do local go = m:call("get_GameObject") o[#o + 1] = go:call("get_Name") .. " active " .. tostring(m:call("get_isActive")) .. " upd " .. tostring(go:call("get_UpdateSelf")) .. " draw " .. tostring(go:call("get_DrawSelf")) .. " expl " .. tostring(m:call("get_isExplosion")) .. " owner " .. tostring(m:get_field("LaunchOwner") and m:get_field("LaunchOwner"):call("get_Name")) end
if MIS_LIST or not l[1] then return #l .. " missiles: " .. table.concat(o, "; ") end
local T = MIS_AT local q = Quaternion.new(math.cos(math.pi / 4), math.sin(math.pi / 4), 0, 0)
if l[1]:call("get_isActive") then l[1]:call("deactivate") end      -- (one still flying keeps its old place)
l[1]:call("get_GameObject"):call("set_UpdateSelf", true)
local ok, e = pcall(l[1].call, l[1], "activate(via.vec3, via.Quaternion, via.GameObject, System.Single)", Vector3f.new(T[1], T[2] + 25, T[3]), q, B.player(), MIS_V or 0.8)
local tr = l[1]:call("get_GameObject"):call("get_Transform") tr:call("set_Position", Vector3f.new(T[1], T[2] + 25, T[3])) tr:call("set_Rotation", q)      -- (activate leaves it where it was)
return tostring(ok) .. " " .. tostring(e) .. " active " .. tostring(l[1]:call("get_isActive"))
