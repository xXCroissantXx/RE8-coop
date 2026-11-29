local out = {}
for _, tn in ipairs({ "app.GUIMainMenu", "app.GUITitle" }) do
  local td = sdk.find_type_definition(tn)
  for _, m in ipairs(td and td:get_methods() or {}) do
    local n = m:get_name()
    if n:sub(1, 2) == "on" or n:find("TPS") or n:find("Mode") or n:find("Story") or n:find("Continue") then out[#out+1] = tn .. "." .. n end
  end
  for _, f in ipairs(td and td:get_fields() or {}) do
    local n = f:get_name()
    if n:find("TPS") or n:find("Mode") or n:find("Story") then out[#out+1] = tn .. " field " .. n end
  end
end
return table.concat(out, "\n")
