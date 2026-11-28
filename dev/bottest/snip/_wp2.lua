local u = nil
for _, k in ipairs(B.player():call("get_Components"):get_elements()) do if k:get_type_definition():get_full_name():find("^app.PlayerUpdater") then u = k end end
local w = u:call("get_playerGun"):call("get_equipWeaponObject")
local o = {}
local go = w:get_field("<owner>k__BackingField")
o[#o+1] = "weapon GO " .. go:call("get_Name") .. " folder=" .. tostring(go:call("get_Folder") and go:call("get_Folder"):call("get_Path"))
local p = go:call("get_Transform"):call("get_Position") o[#o+1] = string.format("pos %.2f %.2f %.2f", p.x, p.y, p.z)
local par = go:call("get_Transform"):call("get_Parent") o[#o+1] = "parent " .. tostring(par and par:call("get_GameObject"):call("get_Name"))
for _, c in ipairs(go:call("get_Components"):get_elements()) do o[#o+1] = "C " .. c:get_type_definition():get_full_name() end
local mesh = w:get_field("Mesh")
local ok, mr = pcall(mesh.call, mesh, "getMesh") o[#o+1] = "getMesh " .. tostring(ok and mr and mr:call("get_ResourcePath"))
local ok2, mt = pcall(mesh.call, mesh, "get_Material") o[#o+1] = "material " .. tostring(ok2 and mt and mt:call("get_ResourcePath"))
local wc = w:get_field("WwiseContainer")
o[#o+1] = "wwise " .. wc:get_type_definition():get_full_name()
for _, m in ipairs(wc:get_type_definition():get_methods()) do local ps = {} for _, q in ipairs(m:get_param_types()) do ps[#ps+1] = q:get_name() end o[#o+1] = "  M " .. m:get_name() .. "(" .. table.concat(ps, ",") .. ")" end
local pt = wc:get_type_definition():get_parent_type()
o[#o+1] = "  parent " .. tostring(pt and pt:get_full_name())
return table.concat(o, "\n")
