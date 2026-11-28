-- event_stick.lua (dev only): while ES.on, the move stick's force (InputUpdater.getStickForce 3545091776) is answered
-- ES.force and its value/direction (getStickValue / getStickDirectionVec for ES.ids) are left alone. For "EventMove"
-- moments a scene hands to the player (the truck at c02_1_CultHouse 900, player event c21e400_01, 2026-11-28).
ES = ES or { on = false, force = 1.0, n = 0 }
if not ES.hooked then
    ES.hooked = true
    local td = sdk.find_type_definition("app.Input.InputUpdater")
    local ans = false
    sdk.hook(td:get_method("getStickForce"), function(args)
        ans = ES.on and (sdk.to_int64(args[3]) & 0xFFFFFFFF) == 3545091776
    end, function(r)
        if ans then ans = false ES.n = ES.n + 1 return sdk.float_to_ptr(ES.force) end
        return r
    end)
end
return "event stick ready"
