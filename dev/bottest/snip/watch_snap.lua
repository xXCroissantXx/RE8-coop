-- read-only snapshot for the live watcher: story flows, prop states, door states, enemy spawn points
local o = {}
local function add(k, v) o[#o+1] = k .. "\t" .. tostring(v) end
for k, v in pairs(coop8_story_flows and coop8_story_flows() or {}) do add("flow " .. k, v) end
for k, v in pairs(coop8_gimmick_states and coop8_gimmick_states() or {}) do add("prop " .. k, v) end
for id, d in pairs(coop8_world and coop8_world.doors or {}) do
  local ok, st = pcall(function() return d.c:get_field("DoorState") end)
  if ok then add("door " .. id, st) end
end
local E = coop8_enemies
for id, l in pairs(E and E.live or {}) do
  pcall(function()
    local sp = l.info:call("get_isSpawned") == true
    local done = l.info:call("get_isCompleted") == true
    local inst = l.info:call("get_spawnInstance")
    local aw = inst and inst:call("get_DrawSelf") and inst:call("get_UpdateSelf")
    local t = E.tracked and E.tracked[id]
    add("enemy " .. id, (sp and "out" or "-") .. (done and ",done" or "") .. (aw and ",awake" or "") .. (t and t.dead and ",dead" or ""))
  end)
end
local p = B and B.player and B.player()
if not p then local pm = sdk.get_managed_singleton("app.PropsManager") p = pm and pm:get_field("<Player>k__BackingField") end
local pos = p and p:call("get_Transform"):call("get_Position")
add("pos", pos and string.format("%.1f %.1f %.1f", pos.x, pos.y, pos.z) or "-")
add("scene", tostring(coop8_event_running and coop8_event_running()))
return table.concat(o, "\n")
