-- boss_probe.lua (dev only): the boss's health and damage components. BP.hit = n deals n damage the game's own
-- way (addManualDamage from this game's player) before reading; BP.hit = nil only reads.
BP = BP or {}
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local o = {}
for id, e in pairs(coop8_enemies and coop8_enemies.tracked or {}) do
    if id:find("Boss") then
        if BP.hit then
            local pm = sdk.get_managed_singleton("app.PropsManager")
            local pl = pm and pm:get_field("<Player>k__BackingField")
            o[#o + 1] = "hit " .. BP.hit .. ": " .. tostring(pcall(e.dc.call, e.dc, "addManualDamage(via.GameObject, System.Single)", pl, BP.hit + 0.0))
        end
        local dct = e.dc:get_type_definition():get_full_name()
        o[#o + 1] = string.format("%s dc=%s hp=%s/%s dead=%s puppet=%s", id, dct, tostring(safe(e.dc.call, e.dc, "get_health")),
            tostring(safe(e.dc.call, e.dc, "get_maxHealth")), tostring(safe(e.dc.call, e.dc, "get_isDead")),
            tostring(coop8_enemies.puppets[id] ~= nil))
        local comps = {}
        for _, c in ipairs(e.go:call("get_Components"):get_elements()) do
            local n = c:get_type_definition():get_full_name()
            if n:find("Damage") or n:find("Boss") or n:find("Phase") or n:find("Hp") or n:find("Health") then comps[#comps + 1] = n end
        end
        o[#o + 1] = "   components: " .. table.concat(comps, ", ")
    end
end
BP.hit = nil
return #o == 0 and "no boss tracked" or table.concat(o, "\n")
