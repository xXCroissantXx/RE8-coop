-- _mm_decide2.lua (dev probe): _mm_decide.lua without the getters (get_isForbidInputForFadeSystem ran every frame).
-- (changeMenu, getMenuType with its answer, the on<Item> handlers) with the list's selected index. Logging only:
-- every hook returns the game's own result. bot.mmdec2.log -> reframework/data/coop8_mm_decide2.txt.
bot.mmdec2 = { log = {} }
local function sel_of(o)
    local ok, r = pcall(function() return o:call("get_scrollList"):call("get_SelectedIndex") end)
    return ok and tostring(r) or "-"
end
local function add(s)
    local D = bot.mmdec2
    D.log[#D.log + 1] = string.format("%.2f %s", os.clock(), s)
    if #D.log > 400 then table.remove(D.log, 1) end
    fs.write("coop8_mm_decide2.txt", table.concat(D.log, "\n"))
end
if not bot.mmdec2_hooked then
    bot.mmdec2_hooked = true
    local want = { changeMenu = true, getMenuType = true, onOption = true, onContinue = true, onLoadGame = true, onNewGame = true,
        onBonusMenu = true, onStore = true, onExit = true, onCampaignStore = true, onFinishChildMenu = true, scrollListSelectionChanged = true }
    for _, tn in ipairs({ "app.GUIMainMenu", "app.GUIDriver" }) do
        for _, m in ipairs(sdk.find_type_definition(tn):get_methods()) do
            local n = m:get_name()
            local low = n:lower()
            if (tn == "app.GUIMainMenu" and want[n]) or (tn == "app.GUIDriver" and (low:find("decide") or low:find("click") or low:find("select") or low:find("input")) and not n:find("^[gs]et_")) then
                pcall(sdk.hook, m, function(args)
                    pcall(function()
                        local o = sdk.to_managed_object(args[2])
                        local extra = ""
                        if n == "getMenuType" then extra = " arg=" .. tostring(sdk.to_int64(args[3]) & 0xFFFFFFFF) end
                        local tname = o and o:get_type_definition():get_full_name() or "?"
                        if tn == "app.GUIDriver" and tname ~= "app.GUIMainMenu" then return end
                        add("CALL " .. tn .. "." .. n .. " sel=" .. (o and sel_of(o) or "-") .. extra)
                    end)
                end, function(ret)
                    if n == "getMenuType" then pcall(add, "  -> " .. tostring(sdk.to_int64(ret) & 0xFFFFFFFF)) end
                    return ret
                end)
            end
        end
    end
end
return "hooked"
