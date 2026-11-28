local im = sdk.get_managed_singleton("app.InventoryManager")
local o = {}
local function dump(obj, label, depth)
  if not obj or depth > 2 then return end
  local t = obj:get_type_definition()
  o[#o+1] = string.rep("  ", depth) .. label .. " : " .. t:get_full_name()
  while t and t:get_full_name() ~= "System.Object" do
    for _, f in ipairs(t:get_fields()) do if not f:is_static() then local ok, v = pcall(f.get_data, f, obj)
      if ok and type(v) == "userdata" then
        local tn = pcall(function() return v:get_type_definition():get_full_name() end) and v:get_type_definition():get_full_name() or "?"
        local extra = ""
        local okc, n = pcall(v.call, v, "get_Count") if okc and n then extra = " count=" .. n end
        if tn:find("Prefab") or tn:find("Holder") then o[#o+1] = string.rep("  ", depth + 1) .. f:get_name() .. " : " .. tn .. extra end
        if tn:find("Prefab") and depth < 2 then dump(v, f:get_name(), depth + 1) end
      end end end
    t = t:get_parent_type()
  end
end
dump(im:call("get_instanceHolder"), "instanceHolder", 0)
dump(im:call("get_userdata"), "userdata", 0)
return table.concat(o, "\n")
