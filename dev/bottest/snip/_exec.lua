-- _exec.lua (dev only): the Executioner (em1600, Rose's castle) as this game has him: his cores (id, state, health), phase, power state.
-- EX_HIT = { index, damage }: our player's shot on that core
local out = {}
for id, e in pairs(coop8_enemies.tracked) do if id:find("em1600", 1, true) and coop8_alive(e.go) then
    local core = e.up:call("get_characterCore")
    local l = core:get_field("CoreList")
    out[#out + 1] = string.format("%s copy=%s hp=%s phase=%s act=%s", id:match("[^/]+$"), tostring(coop8_enemies.puppets[id] ~= nil), tostring(e.dc:call("get_health")),
        tostring(select(2, pcall(core.call, core, "getPhaseIndex"))), tostring(e.act or "-"))
    for i = 0, l:call("get_Count") - 1 do
        local c, w = l:call("get_Item", i), {}
        for _, f in ipairs(c:get_type_definition():get_fields()) do if not f:is_static() then local v = f:get_data(c)
            local t = type(v)
            if t == "number" or t == "boolean" then w[#w + 1] = f:get_name():gsub("k__BackingField", "") .. "=" .. (t == "number" and string.format("%g", v) or tostring(v)) end end end
        local dc = c:get_field("DamageController")
        if EX_HIT and EX_HIT[1] == i then
            -- (as a bullet of our player's comes in: a hit of its own, not the controller's ManualDamageInfo)
            w[#w + 1] = "HIT " .. tostring(select(2, pcall(function()
                dc:call("addManualDamage(via.GameObject, System.Single)", B.player(), EX_HIT[2] + 0.0)
                local info = dc:get_field("ManualDamageInfo") dc:set_field("ManualDamageInfo", nil)
                dc:call("addHitDamage", info) return "ok"
            end))) EX_HIT = nil
        end
        local pr = c:get_field("Param") local id = pr and pr:get_field("coreNo") or ""
        table.insert(w, 1, string.format("no=%s health=%.0f/%.0f", tostring(c:call("get_coreNo")), dc:call("get_health"), dc:call("get_maxHealth")))
        out[#out + 1] = "   " .. i .. " " .. table.concat(w, " ")
    end
end end
return table.concat(out, string.char(10))
