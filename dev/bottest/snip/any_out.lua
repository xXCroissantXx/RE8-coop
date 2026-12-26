-- any_out.lua (dev): the four nearest waiting enemies of whatever map this is, brought out with the game's own request
local st = sdk.find_type_definition('app.Spawn.SpawnStateName'):get_field('Spawn'):get_data(nil)
local me, l2, n = B.player():call('get_Transform'):call('get_Position'), {}, 0
for id, l in pairs(coop8_enemies.live or {}) do
    if l.info:call('get_isSpawned') ~= true and l.info:call('get_isCompleted') ~= true then
        local ok, p = pcall(function() return l.info:call('get_GameObject'):call('get_Transform'):call('get_Position') end)
        if ok and p then l2[#l2 + 1] = { id = id, i = l.info, d = (p.x - me.x) ^ 2 + (p.y - me.y) ^ 2 + (p.z - me.z) ^ 2, p = p } end
    end
end
table.sort(l2, function(a, b) return a.d < b.d end)
local out = {}
for k = 1, math.min(4, #l2) do
    local x = l2[k]
    out[#out + 1] = string.format('%s %.0fm %s at %.0f %.0f %.0f', x.id, math.sqrt(x.d), tostring(pcall(x.i.call, x.i, 'requestSpawn', st, nil)), x.p.x, x.p.y, x.p.z)
end
return #l2 .. ' waiting: ' .. table.concat(out, ' | ')
