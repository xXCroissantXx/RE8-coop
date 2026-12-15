-- lyc_out.lua (dev): the barn's waiting lycans for the way back (R_*) brought out with the game's own request
local st = sdk.find_type_definition('app.Spawn.SpawnStateName'):get_field('Spawn'):get_data(nil)
local n = 0
for id, l in pairs(coop8_enemies.live or {}) do
    if id:find('Barn_01/em1240_SpawnInfo_R_', 1, true) and l.info:call('get_isSpawned') ~= true and l.info:call('get_isCompleted') ~= true then
        if pcall(l.info.call, l.info, 'requestSpawn', st, nil) then n = n + 1 end
    end
end
return 'asked out: ' .. n
