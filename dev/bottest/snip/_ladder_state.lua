local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local L = nil
for _, c in ipairs(B.find_all("app.Ladder")) do local q = c:call("get_GameObject"):call("get_Transform"):call("get_Position") if math.abs(q.x - 5.17) < 0.3 then L = c end end
if not L then return "ladder not loaded" end
LADDER = L
local o = {}
local function dump(obj, label)
  if not obj then o[#o+1] = label .. ": nil" return end
  local t = obj:get_type_definition()
  local s = {}
  while t and t:get_full_name() ~= "System.Object" and not t:get_full_name():find("^via%.Component") do
    for _, f in ipairs(t:get_fields()) do if not f:is_static() then local v = safe(f.get_data, f, obj)
      if type(v) ~= "userdata" then s[#s+1] = f:get_name() .. "=" .. tostring(v) end end end
    t = t:get_parent_type()
  end
  o[#o+1] = label .. ": " .. table.concat(s, " ")
end
dump(L, "Ladder")
for _, f in ipairs({ "UpStartColliderGameObject", "DownStartColliderGameObject" }) do
  local g = L:get_field(f)
  dump(g and g:call("getComponent(System.Type)", sdk.typeof("app.LadderCollider")), f)
end
for _, f in ipairs({ "UpEventGameObject", "DownEventGameObject" }) do
  local g = L:get_field(f)
  local ga = g and g:call("getComponent(System.Type)", sdk.typeof("app.GameEventAction"))
  local s = {}
  for _, m in ipairs({ "get_IsRunning", "get_isRunning", "isRunning", "get_IsPlaying", "get_IsEnable", "get_Enabled" }) do
    local v = ga and safe(ga.call, ga, m) if v ~= nil then s[#s+1] = m .. "=" .. tostring(v) end
  end
  local mj = g and g:call("getComponent(System.Type)", sdk.typeof("via.motion.MotionJackFsm2"))
  local tg = mj and safe(mj.call, mj, "get_TargetGameObject")
  s[#s+1] = "jack target=" .. tostring(tg and tg:call("get_Name"))
  o[#o+1] = f .. " event: " .. table.concat(s, " ")
end
local u = nil
for _, k in ipairs(B.player():call("get_Components"):get_elements()) do if k:get_type_definition():get_full_name():find("^app.PlayerUpdater") then u = k end end
local mv = u:call("get_playerMovement")
local aid = mv:get_field("ActionID")
o[#o+1] = "bot ActionID=" .. tostring(aid and aid:get_field("V")) .. " noneOp=" .. tostring(u:call("get_playerstatus"):call("get_isPlayerNoneOperatable"))
return table.concat(o, "\n")
