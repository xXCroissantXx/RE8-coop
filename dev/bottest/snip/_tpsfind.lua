local out = {}
for _, tn in ipairs({ "app.SceneTransitionManager", "app.GameRecordManager", "app.UtilApp", "app.SaveLoadHelper", "app.GameManager", "app.SaveDataManager", "app.OptionManager", "app.GameStatusManager", "app.MainMenuManager", "app.DLCManager" }) do
  local td = sdk.find_type_definition(tn)
  if td then
    for _, m in ipairs(td:get_methods()) do
      local n = m:get_name()
      if n:find("TPS") or n:find("Tps") or n:find("ThirdPerson") or n:find("Fps") or n:find("FPS") then
        local ps = {}
        for _, p in ipairs(m:get_param_types() or {}) do ps[#ps+1] = p:get_full_name() end
        out[#out+1] = tn .. "." .. n .. "(" .. table.concat(ps, ",") .. ")" .. (m:is_static() and " static" or "")
      end
    end
    for _, f in ipairs(td:get_fields()) do
      local n = f:get_name()
      if n:find("TPS") or n:find("Tps") then out[#out+1] = tn .. " field " .. n end
    end
  else out[#out+1] = "no " .. tn end
end
return table.concat(out, "\n")
