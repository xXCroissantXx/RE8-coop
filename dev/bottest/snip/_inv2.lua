local im = sdk.get_managed_singleton("app.InventoryManager")
local inv = im:call("get_activeInventory")
local o = { "type " .. inv:get_type_definition():get_full_name() }
for _, f in ipairs(inv:get_type_definition():get_fields()) do if not f:is_static() then local ok, v = pcall(f.get_data, f, inv) o[#o+1] = "F " .. f:get_name() .. "=" .. tostring(ok and (type(v)=="userdata" and (pcall(function() return v:get_type_definition():get_full_name() end) and v:get_type_definition():get_full_name()) or v)) end end
for _, m in ipairs(inv:get_type_definition():get_methods()) do local n = m:get_name() if n:find("^get") or n:find("^find") or n:find("Item") then local ps = {} for _, p in ipairs(m:get_param_types()) do ps[#ps+1] = p:get_name() end o[#o+1] = "M " .. n .. "(" .. table.concat(ps, ",") .. ")->" .. m:get_return_type():get_name() end end
return table.concat(o, "\n")
