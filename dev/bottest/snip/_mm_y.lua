-- _mm_y.lua (dev probe, Task 1 step 4): give the main menu's selectMenuList a 7th entry (the Options item, by
-- reference), rebuild the list, label line 7 "Co-op", and hook onOption: on line 7 it logs "COOP DECIDED" and skips
-- the game's Options (void method); on other lines it lets Options run. Logs to reframework/data/coop8_mm_y.txt.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local out = {}
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local m = scene:call("findComponents(System.Type)", sdk.typeof("app.GUIMainMenu")):get_elements()[1]
local sl = m:call("get_scrollList")
local list = m:get_field("selectMenuList")
out[#out + 1] = "before: list=" .. list:call("get_Count") .. " count=" .. sl:call("get_ItemCount") .. " max=" .. sl:call("get_ItemMax")
if list:call("get_Count") == 6 then
    local opt = list:call("get_Item", 3)
    out[#out + 1] = "add Options item: " .. tostring(pcall(list.call, list, "Add", opt))
end
out[#out + 1] = "setItemMax " .. tostring(pcall(sl.call, sl, "set_ItemMax", 7))
out[#out + 1] = "setup " .. tostring(pcall(m.call, m, "setupScrollList"))
out[#out + 1] = "after: list=" .. list:call("get_Count") .. " count=" .. sl:call("get_ItemCount") .. " max=" .. sl:call("get_ItemMax")
local els = sl:call("get_Items"):get_elements()
for i, it in ipairs(els) do
    local c = it:call("get_Child") local txt
    while c do if c:call("get_Name") == "m_name" then txt = c end c = c:call("get_Next") end
    out[#out + 1] = string.format("  row %d %s vis=%s msgid=%s", i - 1, it:call("get_Name"), tostring(it:call("get_Visible")),
        tostring(txt and safe(function() return txt:call("get_MessageId"):call("ToString") end)))
    if i == 7 and txt then out[#out + 1] = "  label Co-op: " .. tostring(pcall(txt.call, txt, "set_Message", "Co-op")) end
end
bot.mmy = bot.mmy or { log = {} }
if not bot.mmy_hooked then
    bot.mmy_hooked = true
    local mt = sdk.find_type_definition("app.GUIMainMenu"):get_method("onOption")
    sdk.hook(mt, function(args)
        local skip = false
        pcall(function()
            local o = sdk.to_managed_object(args[2])
            local idx = o:call("get_scrollList"):call("get_SelectedIndex")
            local Y = bot.mmy
            Y.log[#Y.log + 1] = string.format("%.2f onOption sel=%d%s", os.clock(), idx, idx == 6 and " COOP DECIDED" or "")
            fs.write("coop8_mm_y.txt", table.concat(Y.log, "\n"))
            skip = idx == 6
        end)
        if skip then return sdk.PreHookResult.SKIP_ORIGINAL end
    end, nil)
    out[#out + 1] = "onOption hooked"
end
return table.concat(out, "\n")
