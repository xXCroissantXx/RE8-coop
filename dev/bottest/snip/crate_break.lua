-- crate_break.lua (dev only): CB.how = "event" | "set"; breaks the crate nearest to CB.at (or the player).
CB = CB or {}
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local at = CB.at or B.player():call("get_Transform"):call("get_Position")
local best, bd
for _, c in ipairs(B.find_all("app.PropsBreakItemBoxParam")) do
  local go = c:call("get_GameObject") local p = go:call("get_Transform"):call("get_Position")
  local d = (p.x-at.x)^2 + (p.y-at.y)^2 + (p.z-at.z)^2
  if not bd or d < bd then best, bd = go, d end
end
local up = best:call("getComponent(System.Type)", sdk.typeof("app.PropsUpdater"))
local order = up:get_field("MyPropsOrder")
local bt = best:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
local function node() return safe(function() return bt:call("getCurrentNodeName", 0) end) or "?" end
local o = { "crate " .. best:call("get_Name") .. string.format(" d=%.1f node=%s", math.sqrt(bd), node()) }
if CB.how == "event" then o[#o+1] = "ForEvent " .. tostring(pcall(order.call, order, "PropsBreakSetForEvent"))
elseif CB.how == "set" then o[#o+1] = "BreakSet " .. tostring(pcall(order.call, order, "PropsBreakSet", CB.a or true, CB.b or false, CB.c or false, CB.d or false)) end
return table.concat(o, "\n")
