local u = nil
for _, k in ipairs(B.player():call("get_Components"):get_elements()) do if k:get_type_definition():get_full_name():find("^app.PlayerUpdater") then u = k end end
local w = u:call("get_playerGun"):call("get_equipWeaponObject")
local o = { "weapon " .. w:get_type_definition():get_full_name() }
local t = w:get_type_definition()
while t and t:get_full_name() ~= "System.Object" do
  for _, f in ipairs(t:get_fields()) do if not f:is_static() then local ok, v = pcall(f.get_data, f, w)
    if ok and type(v) == "userdata" then local tn = pcall(function() return v:get_type_definition():get_full_name() end) and v:get_type_definition():get_full_name() or "?"
      local nm = (tn == "via.GameObject") and (" name=" .. tostring(v:call("get_Name"))) or ""
      o[#o+1] = "F " .. f:get_name() .. " : " .. tn .. nm end end end
  t = t:get_parent_type()
end
return table.concat(o, "\n")
