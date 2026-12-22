-- door_walk_rec.lua (dev probe for t_door_event.py keys): while a real key walks the bot at the first village house's
-- door (sm81_051_WoodDoor_00_Door_EventOpen4), records how close it got to a point inside (127.5, -35.7, 193.2), the
-- door's states on the way and whether an event took the player. Read DR.best / DR.pos / DR.states / DR.jacked.
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local go = sc:call("findGameObject(System.String)", "sm81_051_WoodDoor_00_Door_EventOpen4")
local db = go:call("getComponent(System.Type)", sdk.typeof("app.DoorBehavior"))
local to = { 127.5, -35.7, 193.2 }
local ME = { t0 = os.clock(), best = 99, states = {}, last = nil }
DR = ME
re.on_frame(function()
    if DR ~= ME then return end
    local t = os.clock() - ME.t0
    if t > 60 then return end
    local ok, p = pcall(function() return B.player():call("get_Transform"):call("get_Position") end)
    if not ok or not p then return end
    local d = math.sqrt((p.x - to[1]) ^ 2 + (p.z - to[3]) ^ 2)
    if d < ME.best then ME.best = d end
    ME.pos = string.format("%.1f %.1f %.1f", p.x, p.y, p.z)
    local st = db:get_field("DoorState")
    if st ~= ME.last then ME.last = st ME.states[#ME.states + 1] = string.format("%.1f:%s", t, tostring(st)) end
    local mo = B.player():call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    if mo:call("getLayer", 0):call("get_Jacked") == true then ME.jacked = true end
end)
return "recording"
