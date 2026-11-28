-- Dev: log every door state change (state hash, front, angle) to DW.log; DW.take() returns and clears.
_G.DW = _G.DW or { log = {}, doors = {}, t = 0 }
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
if not DW.hooked then
    DW.hooked = true
    re.on_frame(function()
        local now = os.clock()
        if now - DW.t > 1 then
            DW.t = now
            local seen = {}
            for _, c in ipairs(B.find_all("app.DoorBehavior")) do
                local go = c:call("get_GameObject")
                local p = go:call("get_Transform"):call("get_Position")
                local id = string.format("%s@%.1f,%.1f,%.1f", go:call("get_Name"), p.x, p.y, p.z)
                seen[id] = true
                if not DW.doors[id] then DW.doors[id] = { c = c, state = c:get_field("DoorState"), locked = safe(c.call, c, "IsLocked") } end
            end
            for id in pairs(DW.doors) do if not seen[id] then DW.doors[id] = nil end end
        end
        for id, d in pairs(DW.doors) do
            local st, lk = safe(d.c.get_field, d.c, "DoorState"), safe(d.c.call, d.c, "IsLocked")
            if st ~= d.state or lk ~= d.locked then
                DW.log[#DW.log + 1] = string.format("%.2f %s state %s -> %s locked=%s front=%s angle=%.1f dest=%.1f", now, id, tostring(d.state), tostring(st), tostring(lk),
                    tostring(safe(d.c.get_field, d.c, "IsOpenFront")), safe(d.c.get_field, d.c, "NowAngle") or -1, safe(d.c.get_field, d.c, "DestAngle") or -1)
                d.state, d.locked = st, lk
            end
        end
    end)
end
function DW.take() local t = table.concat(DW.log, "\n") DW.log = {} return t end
return "door watch ready"
