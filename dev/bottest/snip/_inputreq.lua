-- _inputreq.lua (dev probe): which GUIManager.isInputRequested(hash, driver) questions are asked in play, by whom.
-- Logging only (the hook returns the game's own answer). bot.inreq.seen: "hash driver-type" -> count.
bot.inreq = { seen = {}, t0 = os.clock(), on = true, n = 0 }
if not bot.inreq_hooked2 then
    bot.inreq_hooked2 = true
    for _, m in ipairs(sdk.find_type_definition("app.GUIManager"):get_methods()) do
        if m:get_name() == "isInputRequested" and #(m:get_param_types() or {}) == 3 then
            sdk.hook(m, function(args)
                pcall(function()
                    local R = bot.inreq
                    if not (R and R.on) then return end
                    if os.clock() - R.t0 > 3 then R.on = false return end
                    local h = sdk.to_int64(args[3]) & 0xFFFFFFFF
                    local o = args[4] and sdk.to_managed_object(args[4])
                    local tn = o and o:get_type_definition():get_full_name() or "nil"
                    local k = h .. " " .. tn
                    R.seen[k] = (R.seen[k] or 0) + 1 R.n = (R.n or 0) + 1
                end)
            end, nil)
        end
    end
end
return "logging 3 s"
