local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local out = {}
for id, e in pairs(coop8_enemies.tracked) do
    if id:find(EM_FILTER or "em1") then
        local go = e.go
        local p = go:call("get_Transform"):call("get_Position")
        local m = go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
        local l0 = m and safe(m.call, m, "getLayer", 0)
        local fsm = go:call("getComponent(System.Type)", sdk.typeof("via.motion.MotionFsm2"))
        local up = go:call("getComponent(System.Type)", sdk.typeof("app.EnemyUpdater"))
        local think = up and safe(up.call, up, "get_think")
        out[#out + 1] = string.format("%s (%.2f %.2f %.2f) hp=%s layers=%s L0 bank=%s id=%s frame=%.1f/%.1f speed=%s fsm=%s node=%s think=%s enabled=%s",
            id, p.x, p.y, p.z, tostring(e.dc:call("get_health")), tostring(m and safe(m.call, m, "getLayerCount")), tostring(l0 and safe(l0.call, l0, "get_MotionBankID")), tostring(l0 and safe(l0.call, l0, "get_MotionID")),
            l0 and safe(l0.call, l0, "get_Frame") or -1, l0 and safe(l0.call, l0, "get_EndFrame") or -1, tostring(l0 and safe(l0.call, l0, "get_Speed")),
            tostring(fsm ~= nil), tostring(fsm and safe(fsm.call, fsm, "getCurrentNodeName", 0)), tostring(think and think:get_type_definition():get_full_name()), tostring(think and safe(think.call, think, "get_Enabled")))
    end
end
return table.concat(out, "\n")
