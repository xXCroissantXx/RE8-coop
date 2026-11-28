local out = {}
for id, e in pairs(coop8_enemies.tracked) do
    local p = e.go:call("get_Transform"):call("get_Position")
    if p.y > -90 and not id:find("Animal") then
        local m = e.go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
        local l0 = m and m:call("getLayer", 0)
        out[#out + 1] = string.format("%s %.2f %.2f %.2f clip %s/%s f%.0f %s hp=%.0f", id:match("/(.*)$"), p.x, p.y, p.z, tostring(l0 and l0:call("get_MotionBankID")), tostring(l0 and l0:call("get_MotionID")),
            l0 and l0:call("get_Frame") or -1, coop8_enemies.puppets[id] and "PUPPET" or "runs here", e.dc:call("get_health"))
    end
end
table.sort(out)
return table.concat(out, "\n")
