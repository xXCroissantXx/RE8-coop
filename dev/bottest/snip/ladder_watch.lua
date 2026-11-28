-- ladder_watch.lua (dev only, read-only): logs what happens when a ladder trigger reacts to the local player, to
-- learn how a climb DOWN starts. Hooks app.LadderCollider.onMovementLadder / onContact / onOverlapping (pre only,
-- nothing changed) and notes the player's position, facing, movement ActionID, walk stick force and layer 0 state.
-- Lines go to reframework/data/coop8_ladder_watch.txt.
_G.LWATCH = _G.LWATCH or { lines = {}, last = {} }
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local function player()
  local pm = sdk.get_managed_singleton("app.PropsManager")
  return pm and safe(pm.get_field, pm, "<Player>k__BackingField")
end
local function state()
  local go = player()
  if not go then return "no player" end
  local tr = go:call("get_Transform")
  local p, q = tr:call("get_Position"), tr:call("get_Rotation")
  local fx, fz = 2 * (q.x * q.z + q.w * q.y), 1 - 2 * (q.x * q.x + q.y * q.y)
  local u
  for _, c in ipairs(go:call("get_Components"):get_elements()) do if c:get_type_definition():get_full_name():find("^app.PlayerUpdater") then u = c end end
  local mv = u and u:call("get_playerMovement")
  local aid = mv and safe(mv.get_field, mv, "ActionID")
  local iu = u and u:call("get_inputUpdater")
  local force = iu and safe(iu.call, iu, "getStickForce", 3545091776, false)
  local L0 = go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion")):call("getLayer", 0)
  return string.format("pos %.2f %.2f %.2f face %.2f %.2f action %s force %s L0 %s jacked %s", p.x, p.y, p.z, fx, fz,
    tostring(aid and safe(aid.get_field, aid, "V")), tostring(force), tostring(L0:call("get_MotionID")), tostring(L0:call("get_Jacked")))
end
if not _G.LWATCH_HOOKED then
  _G.LWATCH_HOOKED = true
  local td = sdk.find_type_definition("app.LadderCollider")
  for _, nm in ipairs({ "onMovementLadder", "onContact", "onOverlapping", "onSeparate" }) do
    local m = td:get_method(nm)
    if m then sdk.hook(m, function(args)
      pcall(function()
        local c = sdk.to_managed_object(args[2])
        local now = os.clock()
        local key = nm .. tostring(c:get_address())
        if nm == "onOverlapping" and _G.LWATCH.last[key] and now - _G.LWATCH.last[key] < 0.25 then return end
        _G.LWATCH.last[key] = now
        local w = os.date("%H:%M:%S ") .. string.format("%.2f ", now) .. nm .. " down=" .. tostring(c:get_field("DownCollider")) .. " | " .. state()
        _G.LWATCH.lines[#_G.LWATCH.lines + 1] = w
      end)
    end, function(r) return r end) end
  end
  re.on_frame(function()
    local L = _G.LWATCH
    if #L.lines > 0 and os.clock() - (L.wt or 0) > 2 then
      L.wt = os.clock()
      local old = fs.read("coop8_ladder_watch.txt") or ""
      fs.write("coop8_ladder_watch.txt", old .. table.concat(L.lines, "\n") .. "\n")
      L.lines = {}
    end
  end)
end
return "ladder watch on"
