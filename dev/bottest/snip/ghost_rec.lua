-- ghost_rec.lua (dev probe): the friend's drawn body in this copy, every frame for GREC_SECS s: GREC.rows = "t,x,z,left foot height,right;..."
GREC = { rows = {}, t0 = os.clock(), secs = GREC_SECS or 9 }
local G = GREC
if not GREC_HOOKED then GREC_HOOKED = true re.on_frame(function() if GREC and GREC.look then local ok, e = pcall(GREC.look) if not ok then GREC.err = tostring(e) end end end) end
G.look = function()
    local t = os.clock() - G.t0
    if t > G.secs then G.look = nil return end
    local root, shown = coop8_ghost_body()
    if not root then return end
    local tr = root:get_type_definition():get_full_name() == "via.Transform" and root or root:call("get_Transform")
    local p = tr:call("get_Position")
    G.rows[#G.rows + 1] = string.format("%.3f,%.3f,%.3f,%s", t, p.x, p.z, shown and 1 or 0)
end
return "ok"
