-- _rec18.lua (dev only; _rec16.lua for the doll): writes down each change of em1800's body in its pool and of every em1800 spawn point, 30 x a second. Read R18.out
R18 = { out = {}, last = {}, t = 0 }
local me = R18
local N = {} for _, f in ipairs(sdk.find_type_definition("app.Spawn.SpawnStateName"):get_fields()) do if f:is_static() then local v = f:get_data(nil) if type(v) == "number" then N[v] = f:get_name() end end end
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene()")
local function note(k, s) if me.last[k] ~= s then me.last[k] = s me.out[#me.out + 1] = os.date("%H:%M:%S ") .. string.format("%.2f ", os.clock()) .. k .. ": " .. s end end
re.on_pre_application_entry("LateUpdateBehavior", function()
  if R18 ~= me or os.clock() - me.t < 0.03 or #me.out > 3000 then return end me.t = os.clock()
  local ok, err = pcall(function()
    local ps = sc:call("findComponents(System.Type)", sdk.typeof("app.SpawnInstancePool"))
    for _, p in ipairs(coop8_elements(ps)) do local g = p:call("get_GameObject")
      if g:call("get_Name") == "em1800Pool" then local l = p:get_field("SpawnInstanceList") or p:call("get_SpawnInstanceList")
        for i = 0, (l and l:call("get_Count") or 0) - 1 do local s = l:call("get_Item", i) local go = s:call("get_instance")
          note("BODY" .. i, string.format("thinkoff=%s use=%s upd=%s draw=%s req=%s poolupd=%s", (function() local o = s:call("get_order") local t = o and (o:get_field("ThinkOffOwners") or o:get_field("<ThinkOffOwners>k__BackingField")) return tostring(t and t:call("get_Count")) end)(), tostring(s:get_field("useMark") or s:call("get_useMark")), tostring(go and go:call("get_UpdateSelf")), tostring(go and go:call("get_DrawSelf")), tostring(s:get_field("LatestRequester")), tostring(g:call("get_UpdateSelf")))) end end end
    for k, l in pairs(coop8_enemies.live or {}) do if k:find("/em1800_") then local i = l.info local h = i:get_field("CurrentStateHash")
      note(k, string.format("%s spawned=%s done=%s failed=%s", N[h] or tostring(h), tostring(i:call("get_isSpawned")), tostring(i:call("get_isCompleted")), tostring(i:call("get_isLatestRequestFaild")))) end end
  end)
  if not ok and not me.err then me.err = tostring(err) me.out[#me.out + 1] = "ERR " .. me.err end
end)
if not R18_HOOK then R18_HOOK = true
  for _, tn in ipairs({ "app.Spawn.SpawnInfo", "app.Spawn.EnemySpawnInfo" }) do for _, m in ipairs(sdk.find_type_definition(tn):get_methods()) do local n = m:get_name()
    if ({ requestSpawn = 1, requestKill = 1, killInstance = 1, cancelRequest = 1, requestSuspend = 1, requestThinkOff = 1, requestThinkOn = 1, requestOrder = 1, clear = 1 })[n] then
      sdk.hook(m, function(a) pcall(function() local o = sdk.to_managed_object(a[2]) if o and o:call("get_GameObject"):call("get_Name"):find("em1800", 1, true) then
        local key = "?" for k, l in pairs(coop8_enemies.live or {}) do if l.info == o or l.info:get_address() == o:get_address() then key = k end end
        local why = "" if n == "cancelRequest" then why = sdk.to_managed_object(a[3]):call("ToString()") elseif n == "requestSpawn" or n == "requestOrder" then why = N[sdk.to_int64(a[3]) & 0xffffffff] or "" end
        R18.out[#R18.out + 1] = os.date("%H:%M:%S ") .. string.format("%.2f ", os.clock()) .. "   call " .. n .. " " .. key .. " " .. tostring(why) end end) end, function(r) return r end) end end end
end
return "recording"
