-- t_bag_update.lua (dev test, one bot in play): what the mod puts in a bag or takes out, it does inside the inventory's own update
-- (app.InventoryManager.doUpdate): anywhere else the game crashes within about a hundred changes (2026-12-15, t_bag_stress.py).
local ID = 2501715407
TBU = { result = nil, inside = 0, outside = {} }
local MINE = TBU          -- (an earlier run's watcher is still there, its time long up: it must not judge this one)
if not TBU_HOOKED then
    TBU_HOOKED = true
    local function note(what) return function()
        if not TBU or TBU.result then return end
        if coop8_bag_updating then TBU.inside = TBU.inside + 1 else TBU.outside[#TBU.outside + 1] = what end
    end end
    local function same(r) return r end
    sdk.hook(sdk.find_type_definition("app.InventoryManager"):get_method("createAndAddItem"), note("createAndAddItem"), same)
    for _, n in ipairs({ "addItem", "removeItem" }) do sdk.hook(sdk.find_type_definition("app.Inventory"):get_method(n), note(n), same) end
end
local q = coop8_items.inv_queue
q[#q + 1] = { kind = "now", item = ID, count = 1, why = "t_bag_update" }
q[#q + 1] = { kind = "remove", item = ID, why = "t_bag_update" }
q[#q + 1] = { kind = "now", item = ID, count = 1, why = "t_bag_update" }
q[#q + 1] = { kind = "remove", item = ID, why = "t_bag_update" }
local t0 = os.clock()
re.on_frame(function()
    if TBU ~= MINE or TBU.result or (os.clock() - t0 < 12 and #coop8_items.inv_queue > 0) or os.clock() - t0 < 3 then return end
    local ok = #TBU.outside == 0 and TBU.inside >= 3 and #coop8_items.inv_queue == 0
    TBU.result = (ok and "PASS" or "FAIL") .. " t_bag_update: " .. TBU.inside .. " changes in the bag's own update, " .. #TBU.outside ..
        " elsewhere " .. table.concat(TBU.outside, " ") .. ", " .. #coop8_items.inv_queue .. " waiting"
end)
return "running"
