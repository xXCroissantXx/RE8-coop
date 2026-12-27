-- tps_move.lua (dev probe): the number fields of the third-person player's movement object whose name says InterFrame / InterSec / Sprint / Dash. MSET sets some first.
local u for _, c in ipairs(B.player():call("get_Components"):get_elements()) do if c:get_type_definition():get_full_name():find("^app.PlayerUpdater") then u = c end end
local m = u:call("get_playerMovement")
local out, t = { m:get_type_definition():get_full_name() }, m:get_type_definition()
for k, v in pairs(MSET or {}) do m:set_field("<" .. k .. ">k__BackingField", v + 0.0) end MSET = nil
while t do
    for _, f in ipairs(t:get_fields()) do
        local n = f:get_name()
        if n:find("Inter") or n:find("Sprint") or n:find("Dash") then local ok, v = pcall(m.get_field, m, n) if ok and type(v) ~= "userdata" then out[#out + 1] = n .. "=" .. tostring(v) end end
    end
    t = t:get_parent_type()
end
return table.concat(out, " ")
