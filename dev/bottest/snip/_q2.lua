local ID = "MutationMadamBoss"
local o = {}
for id, l in pairs(coop8_enemies.live) do
  if id:find(ID, 1, true) then
    o[#o+1] = id .. " spawned=" .. tostring(l.info:call("get_isSpawned")) .. " completed=" .. tostring(l.info:call("get_isCompleted")) .. " inst=" .. tostring(l.info:call("get_spawnInstance") ~= nil)
  end
end
return table.concat(o, "\n")
