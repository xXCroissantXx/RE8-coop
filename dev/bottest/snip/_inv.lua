local im = sdk.get_managed_singleton("app.InventoryManager")
if not im then return "no InventoryManager" end
local o = { "InventoryManager" }
local t = im:get_type_definition()
for _, m in ipairs(t:get_methods()) do
  local ps = {} for _, p in ipairs(m:get_param_types()) do ps[#ps+1] = p:get_name() end
  o[#o+1] = "M " .. m:get_name() .. "(" .. table.concat(ps, ",") .. ")->" .. m:get_return_type():get_name()
end
for _, f in ipairs(t:get_fields()) do if not f:is_static() then local ok, v = pcall(f.get_data, f, im) o[#o+1] = "F " .. f:get_name() .. "=" .. tostring(ok and (type(v)=="userdata" and (pcall(function() return v:get_type_definition():get_full_name() end) and v:get_type_definition():get_full_name()) or v)) end end
return table.concat(o, "\n")
