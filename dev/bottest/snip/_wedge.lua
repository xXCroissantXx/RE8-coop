-- _wedge.lua (dev only): what stands round the player within 0.8 m, by name, at shin, chest and head height
local p = B.player():call("get_Transform"):call("get_Position") local o, seen = { string.format("at %.2f,%.2f,%.2f", p.x, p.y, p.z) }, {}
for k = 0, 15 do local a = k * math.pi / 8 for _, h in ipairs({ 0.3, 0.9, 1.5 }) do
    local hit, what = PB.ray({ p.x, p.y + h, p.z }, { p.x + math.sin(a) * 0.8, p.y + h, p.z + math.cos(a) * 0.8 })
    if hit then _, what = PB.ray({ p.x, p.y + h, p.z }, { p.x + math.sin(a) * 0.8, p.y + h, p.z + math.cos(a) * 0.8 }) local d = math.sqrt((hit.x - p.x) ^ 2 + (hit.z - p.z) ^ 2) o[#o + 1] = string.format("%d°/%.1f %.2f %s", k * 22.5, h, d, tostring(what)) end end end
return table.concat(o, " ; ")
