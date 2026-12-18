-- lap_trace.lua (dev, read-only): which slot the game asks its New Game+ questions about, and the answers (LAPT.log)
LAPT = LAPT or { log = {} }
LAPT.log, LAPT.t0 = {}, os.clock()
if not LAPT_HOOKED then
    LAPT_HOOKED = true
    for _, n in ipairs({ "canLapNewGame", "isLapContinuousGame" }) do
        local asked
        sdk.hook(sdk.find_type_definition("app.GameRecordManager"):get_method(n), function(args)
            asked = sdk.to_int64(args[3]) & 0xFFFFFFFF
            if asked >= 0x80000000 then asked = asked - 0x100000000 end
        end, function(r)
            LAPT.log[#LAPT.log + 1] = string.format("%.1f %s(%s)=%d", os.clock() - LAPT.t0, n, tostring(asked), sdk.to_int64(r) & 1)
            return r
        end)
    end
end
return "tracing the New Game+ questions"
