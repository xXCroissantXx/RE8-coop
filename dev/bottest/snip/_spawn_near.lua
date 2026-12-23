-- _spawn_near.lua (dev): the waiting enemies within SN_R m of our player brought out with the game's own request, SN_N at most
local st = sdk.find_type_definition('app.Spawn.SpawnStateName'):get_field('Spawn'):get_data(nil)
local me = B.player():call("get_Transform"):call("get_Position")
local list, n, o = {}, 0, {}
for id, l in pairs(coop8_enemies.live or {}) do
    local p = l.info:call("get_GameObject"):call("get_Transform"):call("get_Position")
    local d = (p - me):length()
    if d < (SN_R or 25) and not l.inst then list[#list + 1] = { d = d, id = id, l = l } end
end
table.sort(list, function(a, b) return a.d < b.d end)
for _, x in ipairs(list) do
    if n >= (SN_N or 4) then break end
    local ok, r = pcall(x.l.info.call, x.l.info, 'requestSpawn', st, nil)
    n = n + 1
    o[#o + 1] = string.format("%s %.0f m %s %s", x.id, x.d, tostring(ok), tostring(x.l.info:call("get_isCompleted")))
end
return "asked out: " .. n .. " | " .. table.concat(o, " | ")
