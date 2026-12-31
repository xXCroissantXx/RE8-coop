-- _put_baby.lua (dev only): House Beneviento's baby stood at BABY_AT = {x, y, z} (in the game that runs it)
for id, e in pairs(coop8_enemies.tracked) do if id:find("/em1380") and not e.dead and not coop8_enemies.puppets[id] then
    local v = Vector3f.new(BABY_AT[1], BABY_AT[2], BABY_AT[3])
    e.go:call("get_Transform"):call("set_Position", v)
    local cc = e.go:call("getComponent(System.Type)", sdk.typeof("via.physics.CharacterController")) if cc then cc:call("warp") end
    return "put" end end
return "not run here"
