local GETTER = "get_playerWeaponChange"
local u = nil
for _, c in ipairs(B.player():call("get_Components"):get_elements()) do if c:get_type_definition():get_full_name() == "app.PlayerUpdaterPl1001" then u = c end end
local obj = u:call(GETTER)
local o = { obj:get_type_definition():get_full_name() }
local t = obj:get_type_definition()
while t and t:get_full_name() ~= "System.Object" do
  for _, f in ipairs(t:get_fields()) do if not f:is_static() then local ok, v = pcall(f.get_data, f, obj) local s = tostring(v) if ok and type(v) == "userdata" then s = pcall(function() return v:get_type_definition():get_full_name() end) and v:get_type_definition():get_full_name() or s end o[#o+1] = "F " .. f:get_name() .. "=" .. s end end
  for _, m in ipairs(t:get_methods()) do local ps = {} for _, p in ipairs(m:get_param_types()) do ps[#ps+1] = p:get_name() end o[#o+1] = "M " .. m:get_name() .. "(" .. table.concat(ps, ",") .. ")->" .. m:get_return_type():get_name() end
  t = t:get_parent_type()
end
return table.concat(o, "\n")
