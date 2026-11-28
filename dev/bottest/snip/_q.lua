local o = {}
local gm = sdk.get_managed_singleton("app.GameOverManager")
o[#o+1] = "GameOverManager=" .. tostring(gm ~= nil) .. " running=" .. tostring(gm and gm:call("get_isRunning"))
if gm then for _, f in ipairs(gm:get_type_definition():get_fields()) do if not f:is_static() then o[#o+1] = f:get_name() .. "=" .. tostring(f:get_data(gm)) end end end
local go = B.player()
for _, c in ipairs(go:call("get_Components"):get_elements()) do
  local ok, st = pcall(c.call, c, "get_playerstatus")
  if ok and st then
    for _, n in ipairs({"get_isDead","get_isGameOver","get_isGimmickDeadAction","get_isEnableDie"}) do o[#o+1] = n .. "=" .. tostring(st:call(n)) end
    break
  end
end
return table.concat(o, " ")
