-- t_long_action.lua (dev test, needs the friend's body shown): a whole-body move the friend sent once keeps playing
-- past the old 3 s limit until "wlegs -" arrives (the sender only sends changes).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local root = coop8_ghost_body and coop8_ghost_body()
if not root then return "FAIL no friend body" end
for _, h in ipairs(coop8_event_handlers) do pcall(h, "wlegs 9080 0") end
local ME = { t0 = os.clock(), out = {} }
TLA2 = ME
re.on_frame(function()
    if TLA2 ~= ME or TLA2.done then return end
    local t = os.clock() - TLA2.t0
    local mo = root:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local id = mo and safe(function() return mo:call("getLayer", 0):call("get_MotionID") end)
    if t > 6.0 and not TLA2.at6 then TLA2.at6 = id end
    if t > 6.5 and not TLA2.ended then
        TLA2.ended = true
        for _, h in ipairs(coop8_event_handlers) do pcall(h, "wlegs -") end
    end
    if t > 8.0 then
        TLA2.after = id
        TLA2.done = true
        TLA2.result = (TLA2.at6 == 9080 and TLA2.after ~= 9080) and "PASS" or "FAIL"
        TLA2.result = TLA2.result .. string.format(" clip at 6 s = %s (want 9080), after 'wlegs -' = %s (want not 9080)", tostring(TLA2.at6), tostring(TLA2.after))
    end
end)
return "running: read TLA2.result after 8 s"
