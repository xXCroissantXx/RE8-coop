-- _eveline_press.lua (dev only): this bot's Rose answers the last boss's last attack as a player does: her power held on the boss (the game asks
-- HasTargetFreezeShell), then the big pillar (isInputESPPillarAttack); once she is down (phase Finish), her power aimed and held on her again. EV_PRESS_UNTIL = os.clock() + s. EV_LOG: what the boss's own script saw.
if not EV_HOOKED2 then
    EV_HOOKED2, EV_LOG = true, {}
    local function say(w) if EV_LOG[#EV_LOG] ~= w then EV_LOG[#EV_LOG + 1] = w end end
    local function yes(t, m, name)
        local d = sdk.find_type_definition(t):get_method(m)
        if not d then say("no " .. m) return end
        sdk.hook(d, function() end, function(r)
            if os.clock() < (EV_PRESS_UNTIL or 0) then say("asked " .. name) return sdk.to_ptr(1) end
            return r
        end)
    end
    yes("app.pl3000.Pl3000HandESPActionStateFreeze", "get_HasTargetFreezeShell", "freeze")
    yes("app.pl3000.Pl3000HandESPAction", "isInputESPPillarAttack", "pillar")
    yes("app.pl3000.PlayerStatusPl3000", "get_isESPFreezeAim", "aim")
    local g = sdk.find_type_definition("app.Em1900.Goal.Phase3_3"):get_method("processOwn")
    sdk.hook(g, function(a) pcall(function()
        local o = sdk.to_managed_object(a[2])
        say("goal start=" .. tostring(o:get_field("EventStart")) .. " end=" .. tostring(o:get_field("EventEnd")))
    end) end, function(r) return r end)
    local f = sdk.find_type_definition("app.pl3000.Pl3000ESPStatusController")
    for _, m in ipairs({ "startBattleEm1900FinishEvent", "tryPillarAttackPowerful" }) do
        sdk.hook(f:get_method(m), function() if m:find("start") then say("call " .. m) end end, function(r) return r end)
    end
end
if EV_GO then EV_PRESS_UNTIL, EV_GO = os.clock() + EV_GO, nil end
return table.concat(EV_LOG, " > ")
