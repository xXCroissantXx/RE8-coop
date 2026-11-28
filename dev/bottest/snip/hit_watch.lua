-- hit_watch.lua (dev only, read-only): while HW.on, records clip changes on layer 0 of (HW.who == "self") this
-- game's player or (HW.who == "ghost") the friend's body here, with whether layer 0 is Jacked (a grab / event drives
-- it) and the player's health. HW.dump() returns the log.
HW = HW or { log = {}, on = false, who = "self" }
if not HW.hooked then
    HW.hooked = true
    local last = nil
    re.on_frame(function()
        if not HW.on then return end
        local ok = pcall(function()
            local go
            if HW.who == "ghost" then go = coop8_ghost_body and coop8_ghost_body() else go = B.player() end
            if not go then return end
            local mo = go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
            local l = mo:call("getLayer", 0)
            local id, jk = l:call("get_MotionID"), l:call("get_Jacked")
            local bt = mo:call("get_TargetBankType")
            local key = tostring(id) .. "/" .. tostring(jk) .. "/" .. tostring(bt)
            if key ~= last then
                last = key
                local hp = ""
                if HW.who == "self" then
                    local dc = coop8_revive and coop8_revive.dc_now and coop8_revive.dc_now() or nil
                    hp = dc and (" hp=" .. tostring(dc:call("get_health"))) or ""
                end
                HW.log[#HW.log + 1] = string.format("%.1f clip=%s bt=%s jacked=%s%s", os.clock() - (HW.t0 or 0), tostring(id), tostring(bt), tostring(jk), hp)
                if #HW.log > 400 then table.remove(HW.log, 1) end
            end
        end)
    end)
end
HW.start = function(who) HW.who, HW.log, HW.t0, HW.on = who or "self", {}, os.clock(), true end
HW.dump = function() HW.on = false return table.concat(HW.log, "\n") end
return "ok"
