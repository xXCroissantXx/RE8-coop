-- cc_trace.lua (dev, read-only): which chapter change the game asks for, when (CCT.log, "seconds call(chapter, init)")
CCT = CCT or { log = {} }
CCT.log, CCT.t0 = {}, os.clock()
if not CCT_HOOKED then
    CCT_HOOKED = true
    for _, n in ipairs({ "requestNewGameJump", "requestChangeChapter_InGame", "requestEndCreditsJump", "requestMainMenuJump" }) do
        for _, m in ipairs(sdk.find_type_definition("app.SceneTransitionManager"):get_methods()) do
            if m:get_name() == n then
                local args_n = #m:get_param_types()
                sdk.hook(m, function(args)
                    local to = ""
                    if n == "requestNewGameJump" or n == "requestChangeChapter_InGame" then
                        local ok, s = pcall(function() return sdk.to_managed_object(args[3]):call("ToString") end)
                        to = ok and s or "?"
                    end
                    CCT.log[#CCT.log + 1] = string.format("%.1f %s %s%s", os.clock() - CCT.t0, n, to,
                        (n == "requestNewGameJump" and args_n == 2) and (" init=" .. tostring(sdk.to_int64(args[4]) & 1)) or "")
                end, function(r) return r end)
            end
        end
    end
end
return "tracing chapter changes"
