-- ch_stress.lua (dev): the world read again and again, WHERE = "update" (as the mod does it) or "frame"; CENSUS = true: the world check's own census instead. CS.n = how often.
-- Bots, 2026-12-15, the castle: "update" 600 of 600; "frame" crashed the game at once (InventoryManager.doUpdate, on a worker)
CS = { where = WHERE, n = 0, max = MAX, bad = 0 }
local function one()
    if CS.n >= CS.max then return end
    CS.n = CS.n + 1
    local ok = pcall(function()
        if CENSUS then coop8_check_census_now() return end
        local secs, list = coop8_hostworld_snapshot()
        for k, s in ipairs(secs) do if s:get_type_definition():get_full_name():find("Manager") then coop8_hostworld_write({ s }) end end
        list:call("Clear")
    end)
    if not ok then CS.bad = CS.bad + 1 end
end
if not CS_HOOKED then
    CS_HOOKED = true
    re.on_application_entry("UpdateBehavior", function() if CS and CS.where == "update" then CS.f() end end)
    re.on_frame(function() if CS and CS.where == "frame" then CS.f() end end)
end
CS.f = one
return "go"
