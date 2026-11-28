local out = {}
local names = {}
for _, n in ipairs(sdk.get_managed_singleton and {"app.GameManager","app.GUIManager","app.PlayerManager","app.GameOverManager","app.GameFlowManager","app.SceneTransitionManager","app.GUIGameOver","app.PlayerUpdaterPl1001","app.PlayerStatus","app.SetGameOver","app.GameOverAction","app.RequestGameOver","app.PlayerDeadAction","app.GUIGameOver.Parameter"} or {}) do
  local td = sdk.find_type_definition(n)
  if td then
    for _, m in ipairs(td:get_methods()) do
      local mn = m:get_name()
      local l = mn:lower()
      if l:find("gameover") or l:find("dead") or l:find("die") or n:find("GameOver") then
        local ps = {}
        for _, p in ipairs(m:get_param_types()) do ps[#ps+1] = p:get_full_name() end
        out[#out+1] = n .. "." .. mn .. "(" .. table.concat(ps, ", ") .. ")"
      end
    end
  else out[#out+1] = "no type " .. n end
end
return table.concat(out, "\n")
