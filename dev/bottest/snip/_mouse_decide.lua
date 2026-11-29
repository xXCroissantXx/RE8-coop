-- _mouse_decide.lua (dev probe, Task 1 step 4): log every GUIManager.isInputRequested(hash, driver) that answers
-- true, with the driver's type and the main menu's selected index. Logging only (the game's answer is returned).
-- Results: bot.mdec.log, written to reframework/data/coop8_mdec.txt.
bot.mdec = { log = {}, on = true }
if not bot.mdec_hooked then
    bot.mdec_hooked = true
    for _, m in ipairs(sdk.find_type_definition("app.GUIManager"):get_methods()) do
        if m:get_name() == "isInputRequested" and #(m:get_param_types() or {}) == 3 then
            sdk.hook(m, function(args)
                local s = thread.get_hook_storage()
                s.h = sdk.to_int64(args[3]) & 0xFFFFFFFF
                s.d = args[4]
            end, function(ret)
                pcall(function()
                    local D = bot.mdec
                    if not (D and D.on) then return end
                    if (sdk.to_int64(ret) & 1) == 0 then return end
                    local s = thread.get_hook_storage()
                    local o = s.d and sdk.to_managed_object(s.d)
                    local tn = o and o:get_type_definition():get_full_name() or "nil"
                    local sel = "-"
                    if tn == "app.GUIMainMenu" then local sl = o:call("get_scrollList") sel = tostring(sl and sl:call("get_SelectedIndex")) end
                    D.log[#D.log + 1] = string.format("%.2f TRUE %d %s sel=%s", os.clock(), s.h, tn, sel)
                    fs.write("coop8_mdec.txt", table.concat(D.log, "\n"))
                end)
                return ret
            end)
        end
    end
end
return "logging true answers"
