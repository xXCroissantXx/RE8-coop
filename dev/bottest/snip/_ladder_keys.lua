-- _ladder_keys.lua (dev only): on a ladder the game asks PlayerComponent.isWalkRequested and inputDir (the stick's angle, in degrees; 2026-12-28, read
-- from PlayerMovementEventAction.processLadder). While LK.on, our own player walks, and the stick points at LK.dir: 0 climbs up, 180 climbs down.
LK = LK or { on = false, dir = 180.0, asked = 0 }
if not LK.hooked then
    LK.hooked = true
    local td = sdk.find_type_definition("app.PlayerComponent")
    sdk.hook(td:get_method("isWalkRequested"), function() end, function(r) if LK.on then LK.asked = LK.asked + 1 return sdk.to_ptr(1) end return r end)
    sdk.hook(td:get_method("inputDir"), function() end, function(r) if LK.on then return sdk.float_to_ptr(LK.dir + 0.0) end return r end)
end
return "ok"
