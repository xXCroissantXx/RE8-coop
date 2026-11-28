local o = {}
local function dump(tn)
  local td = sdk.find_type_definition(tn)
  if not td then o[#o+1] = tn .. " none" return end
  for _, m in ipairs(td:get_methods()) do local ps={} for _,p in ipairs(m:get_param_types() or {}) do ps[#ps+1]=p:get_name() end o[#o+1] = tn .. "." .. m:get_name() .. "(" .. table.concat(ps, ",") .. ") -> " .. (m:get_return_type() and m:get_return_type():get_name() or "?") end
  for _, f in ipairs(td:get_fields()) do o[#o+1] = tn .. " field " .. f:get_name() .. " : " .. f:get_type():get_full_name() .. (f:is_static() and " static" or "") end
end
dump("app.PropsRequestOrderUnit")
local crate
for _, c in ipairs(B.find_all("app.PropsConfigure")) do if c:call("get_GameObject"):call("get_Name") == "sm83_076" then crate = c break end end
local ex = crate and crate:call("get_propsRequestExecuter")
o[#o+1] = "executer " .. tostring(ex and ex:get_type_definition():get_full_name())
if ex then dump(ex:get_type_definition():get_full_name()) end
local pm = sdk.get_managed_singleton("app.PropsManager")
for _, m in ipairs(pm:get_type_definition():get_methods()) do local n = m:get_name() if n:lower():find("order") or n:lower():find("request") or n:lower():find("break") then local ps={} for _,p in ipairs(m:get_param_types() or {}) do ps[#ps+1]=p:get_name() end o[#o+1] = "PM." .. n .. "(" .. table.concat(ps, ",") .. ")" end end
return table.concat(o, "\n")
