-- ch_doors.lua (dev probe): the doors that are loaded, the ones with the most saved objects around them first (none: any saved object; CH_ANY = true: too): "x y z fx fz name" a line
local pts, doors, any = {}, {}, {}
for _, m in ipairs(B.find_all("app.SaveMarker")) do
    local ok, p, n, t = pcall(function() local g = m:call("get_GameObject") local t = g:call("get_Transform") return t:call("get_Position"), g:call("get_Name"), t end)
    if ok and p and (math.abs(p.x) > 1 or math.abs(p.z) > 1) then
        pts[#pts + 1] = p
        any[#any + 1] = { p = p, n = n }
        if n:find("^sm81") then
            local okf, f = pcall(function() return t:call("get_AxisZ") end)
            doors[#doors + 1] = { p = p, n = n, f = okf and f or nil }
        end
    end
end
if CH_ANY or #doors == 0 then doors = {} for i = 1, #any, math.max(1, #any // 40) do doors[#doors + 1] = any[i] end end
for _, d in ipairs(doors) do
    d.c = 0
    for _, p in ipairs(pts) do if (p.x - d.p.x) ^ 2 + (p.z - d.p.z) ^ 2 < 225 and math.abs(p.y - d.p.y) < 4 then d.c = d.c + 1 end end
end
table.sort(doors, function(a, b) return a.c > b.c end)
local o = {}
for i = 1, math.min(12, #doors) do local d = doors[i] o[i] = string.format("%.2f %.2f %.2f %.2f %.2f %s", d.p.x, d.p.y, d.p.z, d.f and d.f.x or 0, d.f and d.f.z or 1, d.n) end
return table.concat(o, "\n")
