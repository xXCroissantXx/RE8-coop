local u = nil
for _, k in ipairs(B.player():call("get_Components"):get_elements()) do if k:get_type_definition():get_full_name():find("^app.PlayerUpdater") then u = k end end
local w = u:call("get_playerGun"):call("get_equipWeaponObject")
local go = w:get_field("<owner>k__BackingField")
local tr = go:call("get_Transform")
local o = {}
for _, n in ipairs({ "get_ParentJointName", "get_ParentJoint", "get_SameJointsConstraint", "get_LocalPosition", "get_LocalRotation" }) do
  local ok, v = pcall(tr.call, tr, n)
  o[#o+1] = n .. "=" .. tostring(ok and (type(v) == "userdata" and (pcall(function() return v.x end) and string.format("%.3f %.3f %.3f", v.x, v.y, v.z) or (pcall(function() return v:call("get_Name") end) and v:call("get_Name")) or tostring(v)) or v) or "err")
end
-- player joints with Hand / Wep in the name
local ptr = B.player():call("get_Transform")
local js = ptr:call("get_Joints"):get_elements()
local names = {}
for _, j in ipairs(js) do local n = j:call("get_Name") if n:find("[Hh]and") or n:find("[Ww]ep") or n:find("[Ww]eapon") then names[#names+1] = n end end
o[#o+1] = "joints: " .. table.concat(names, " ")
local hp = tr:call("get_Position") o[#o+1] = string.format("gun world %.2f %.2f %.2f", hp.x, hp.y, hp.z)
return table.concat(o, "\n")
