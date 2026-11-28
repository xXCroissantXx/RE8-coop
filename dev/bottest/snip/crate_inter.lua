-- crate_inter.lua (dev only, read-only): plain fields of the crate's InteractNormal child and the crate's tree state.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local at = CB.at
local best, bd
for _, c in ipairs(B.find_all("app.PropsBreakItemBoxParam")) do
  local go = c:call("get_GameObject") local p = go:call("get_Transform"):call("get_Position")
  local d = (p.x-at.x)^2 + (p.z-at.z)^2
  if not bd or d < bd then best, bd = go, d end
end
local o = {}
local ch = safe(function() return best:call("get_Transform"):call("get_Child") end)
while ch do
  local g = ch:call("get_GameObject")
  o[#o+1] = "child " .. g:call("get_Name") .. " draw=" .. tostring(safe(g.call, g, "get_DrawSelf")) .. " update=" .. tostring(safe(g.call, g, "get_UpdateSelf"))
  for _, c in ipairs(g:call("get_Components"):get_elements()) do
    local tn = c:get_type_definition():get_full_name()
    if tn:find("Interact") then
      local t = c:get_type_definition()
      while t and not t:get_full_name():find("^via%.") do
        for _, f in ipairs(t:get_fields()) do
          if not f:is_static() then local v = safe(c.get_field, c, f:get_name()) if type(v) == "number" or type(v) == "boolean" then o[#o+1] = "  " .. tn .. "." .. f:get_name() .. "=" .. tostring(v) end end
        end
        t = t:get_parent_type()
      end
    end
  end
  ch = safe(ch.call, ch, "get_Next")
end
local bt = best:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
o[#o+1] = "node=" .. tostring(safe(bt.call, bt, "getCurrentNodeName", 0))
return table.concat(o, "\n")
