-- read-only: every enemy spawn point the mod sees, with its state and the enemy's position / health
local o = {}
local E = coop8_enemies
for id, l in pairs(E and E.live or {}) do
  local ok, line = pcall(function()
    local sp = l.info:call("get_isSpawned") == true
    local done = l.info:call("get_isCompleted") == true
    local inst = l.info:call("get_spawnInstance")
    local s = (sp and "out" or "-") .. (done and ",done" or "")
    if inst then
      local p = inst:call("get_Transform"):call("get_Position")
      local aw = inst:call("get_DrawSelf") and inst:call("get_UpdateSelf")
      s = s .. string.format(" %s (%.1f %.1f %.1f)", aw and "awake" or "asleep", p.x, p.y, p.z)
      local t = E.tracked and E.tracked[id]
      if t then s = s .. " hp=" .. tostring(t.hp) .. (t.dead and " dead" or "") end
    end
    return id .. "\t" .. s
  end)
  o[#o+1] = ok and line or (id .. "\terr")
end
table.sort(o)
return table.concat(o, "\n")
