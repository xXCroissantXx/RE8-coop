-- exec_steps.lua (dev only): every step the Executioner's real fight takes in this game (c10_1_Boss, c10_1_Main), and each sendNext the game itself makes.
if not XS then
    XS, XS_LAST = {}, {}
    local t0 = os.clock()
    local function say(w) XS[#XS + 1] = string.format("%.1f %s", os.clock() - t0, w) end
    re.on_frame(function() pcall(function()
        local f = coop8_story_flows() or {}
        for _, n in ipairs({ "c10_1_Boss", "c10_1_Main" }) do local v = tostring(f[n])
            if v ~= "nil" and v ~= "" and XS_LAST[n] ~= v then XS_LAST[n] = v say(n .. "=" .. v) end end
    end) end)
    for _, m in ipairs(sdk.find_type_definition("app.LevelFlowManager"):get_methods()) do if m:get_name() == "sendNext" then
        sdk.hook(m, function() say("sendNext") end, function(r) return r end) end end
end
return table.concat(XS, " | ")
