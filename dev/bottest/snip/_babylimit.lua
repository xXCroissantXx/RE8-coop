-- _babylimit.lua (dev only): how far every player has to be before the baby may leave by itself (MyDirective.SuspendDistance)
for id, e in pairs(coop8_enemies.tracked) do if id:find("em1380") then local c = e.up:call("get_characterCore") local d = c:get_field("MyDirective")
    return "SuspendDistance " .. tostring(d and d:get_field("SuspendDistance")) .. " timer " .. tostring(c:get_field("SuspendTimer")) .. " suspendable " .. tostring(select(2, pcall(c.get_field, c, "IsSuspendable"))) end end return "no baby"
