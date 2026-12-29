-- _where_when.lua (dev only): the player's place as read at each stage of a frame; WW_READ = true: the last values
WW = WW or {}
if WW_READ then WW_READ = nil local o = {} for k, v in pairs(WW) do o[#o + 1] = k .. ": " .. v end table.sort(o) return table.concat(o, "\n") end
local function rd() local ok, s = pcall(function() local go = B.player() local t = go:call("get_Transform") local p, l = t:call("get_Position"), t:call("get_LocalPosition") local par = t:call("get_Parent") local pp = par and par:call("get_Position")
    local mc = go:call("getComponent(System.Type)", sdk.typeof("app.MoveController")) local cc = go:call("getComponent(System.Type)", sdk.typeof("via.physics.CharacterController")) local c = cc and cc:call("get_Position")
    local cam = sdk.get_primary_camera() local cp = cam and cam:call("get_GameObject"):call("get_Transform"):call("get_Position")
    return string.format("%.2f %.2f %.2f local %.2f %.2f %.2f parent %s cc %s cam %s addr %x", p.x, p.y, p.z, l.x, l.y, l.z, pp and string.format("%.2f %.2f %.2f", pp.x, pp.y, pp.z) or "-", c and string.format("%.2f %.2f %.2f", c.x, c.y, c.z) or "-", cp and string.format("%.2f %.2f %.2f", cp.x, cp.y, cp.z) or "-", go:get_address()) end) return tostring(s) end
if not WW_ON then WW_ON = true
    for _, n in ipairs({ "UpdateBehavior", "LateUpdateBehavior", "PrepareRendering", "BeginRendering", "EndRendering" }) do re.on_application_entry(n, function() if WW_N then WW[n] = rd() end end) end
    re.on_frame(function() if WW_N then WW.on_frame = rd() end end)
end
WW_N = true WW.request = rd()
return "on"
