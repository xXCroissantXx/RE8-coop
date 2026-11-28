-- crate_status.lua (dev only, read-only): every plain field of the crate nearest CB.at and of its status/core objects.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local at = CB.at
local best, bd
for _, c in ipairs(B.find_all("app.PropsBreakItemBoxParam")) do
  local go = c:call("get_GameObject") local p = go:call("get_Transform"):call("get_Position")
  local d = (p.x-at.x)^2 + (p.z-at.z)^2
  if not bd or d < bd then best, bd = go, d end
end
local o = {}
local function plain(obj, tag, depth)
  if not obj or depth > 1 then return end
  local td = obj:get_type_definition()
  local t = td
  while t do
    for _, f in ipairs(t:get_fields()) do
      if not f:is_static() then
        local v = safe(obj.get_field, obj, f:get_name())
        local ty = type(v)
        if ty == "number" or ty == "boolean" or ty == "string" then o[#o+1] = tag .. "." .. f:get_name() .. "=" .. tostring(v)
        elseif ty == "userdata" and depth == 0 and f:get_name():lower():find("status") then plain(v, tag .. "." .. f:get_name(), depth + 1) end
      end
    end
    t = t:get_parent_type()
    if t and t:get_full_name():find("^via%.") then break end
  end
end
local pc = best:call("getComponent(System.Type)", sdk.typeof("app.PropsConfigure"))
local rc = safe(pc.call, pc, "getReferenceContainer")
local st = rc and safe(rc.call, rc, "get_propsStatus")
local core = rc and safe(rc.call, rc, "get_propsCore")
local up = best:call("getComponent(System.Type)", sdk.typeof("app.PropsUpdater"))
local order = up and up:get_field("MyPropsOrder")
plain(st, "status", 0)
plain(core, "core", 0)
plain(order, "order", 0)
plain(pc, "configure", 0)
local bt = best:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
o[#o+1] = "node=" .. tostring(safe(bt.call, bt, "getCurrentNodeName", 0))
return table.concat(o, "\n")
