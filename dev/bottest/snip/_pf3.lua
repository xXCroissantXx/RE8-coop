local u = nil
for _, k in ipairs(B.player():call("get_Components"):get_elements()) do if k:get_type_definition():get_full_name():find("^app.PlayerUpdater") then u = k end end
local w = u:call("get_playerGun"):call("get_equipWeaponObject")
if not w then return "no weapon in hand" end
local spec = w:get_field("<spec>k__BackingField")
local o = { "spec " .. spec:get_type_definition():get_full_name() }
local t = spec:get_type_definition()
while t and t:get_full_name() ~= "System.Object" do
  for _, f in ipairs(t:get_fields()) do if not f:is_static() then local ok, v = pcall(f.get_data, f, spec)
    local s = tostring(v)
    if ok and type(v) == "userdata" then
      s = pcall(function() return v:get_type_definition():get_full_name() end) and v:get_type_definition():get_full_name() or "?"
      local okp, p = pcall(v.call, v, "get_Path") if okp and p then s = s .. " path=" .. p end
      local okr, r = pcall(v.call, v, "get_ResourcePath") if okr and r then s = s .. " res=" .. r end
    end
    o[#o+1] = "F " .. f:get_name() .. "=" .. s end end
  t = t:get_parent_type()
end
return table.concat(o, "\n")
