local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local o = {}
for _, c in ipairs(coop8_elements(scene:call("findComponents(System.Type)", sdk.typeof("app.InteractItemGet")))) do
  local go = c:call("get_GameObject")
  local p = go:call("get_Transform"):call("get_Position")
  for _, at in ipairs(PK_AT) do
    if (p.x - at[1]) ^ 2 + (p.z - at[3]) ^ 2 < 1.0 then
      local core = c:get_field("ItemCore")
      local w = core and (core:get_field("<work>k__BackingField") or core:call("get_work"))
      o[#o + 1] = string.format("%s at %.1f %.1f %.1f: id=%s n=%s", go:call("get_Name"), p.x, p.y, p.z, tostring(w and w:get_field("ItemID")), tostring(w and w:get_field("StackSize")))
    end
  end
end
return table.concat(o, string.char(10))
