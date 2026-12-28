-- _guns_in.lua (dev only, this copy's bag in memory): GI_NAME ("ri3037"): that weapon into the bag if it isn't there (inside the inventory's update),
-- then in hand. GI.out says what happened. GI_NAME = nil: lists the weapons the game has.
if not GI_NAME then
    local o, td = {}, sdk.find_type_definition("app.ObjectNames")
    for _, f in ipairs(td:get_fields()) do local n = f:get_name() if n:find("^ri3%d%d%d$") then o[#o + 1] = n end end
    return table.concat(o, " ")
end
GI = { step = 0, out = {}, t = os.clock() }
local im = sdk.get_managed_singleton("app.InventoryManager")
local f = sdk.find_type_definition("app.ObjectNames"):get_field(GI_NAME)
if not f then return "no such name" end
GI.id = f:get_data(nil)
local function find()
    local items = im:call("get_activeInventory"):call("get_items")
    for i = 0, items:call("get_Count") - 1 do
        local it = items:call("get_Item", i) local w = it:call("get_work")
        if w and w:get_field("ItemID") == GI.id then return it end
    end
end
coop8_bag_jobs.guns_in = function()
    if GI.step ~= 0 then return end
    GI.step = 1
    -- (room for it: the ones put in before go, but the last, which may still be in hand)
    local inv = im:call("get_activeInventory")
    GI_ADDED = GI_ADDED or {}
    while #GI_ADDED > 1 do
        local old, items = table.remove(GI_ADDED, 1), inv:call("get_items")
        for i = items:call("get_Count") - 1, 0, -1 do local w = items:call("get_Item", i):call("get_work") if w and old ~= GI.id and w:get_field("ItemID") == old then inv:call("removeItem", w, false) break end end
    end
    if not find() then GI_ADDED[#GI_ADDED + 1] = GI.id GI.out[#GI.out + 1] = "added " .. tostring(im:call("createAndAddItem", GI.id, 1, 0, 0)) end
end
if not GI_HOOK then
    GI_HOOK = true
    re.on_application_entry("UpdateBehavior", function() if GI and GI.tick then pcall(GI.tick) end end)
end
GI.tick = function()
    if GI.step ~= 1 or os.clock() - GI.t < 1.0 then return end
    GI.step = 2
    local ok, e = pcall(function()
        local it, u = find(), nil
        for _, k in ipairs(coop8_elements(B.player():call("get_Components"))) do if k:get_type_definition():get_full_name():find("^app.PlayerUpdater") then u = k end end
        GI.out[#GI.out + 1] = "item " .. tostring(it and it:get_type_definition():get_name()) .. " equip " .. tostring(it and u:call("get_playerWeaponChange"):call("requestUseItem", it, false, false))
        local go = it:get_field("<owner>k__BackingField")
        local m = go and go:call("getComponent(System.Type)", sdk.typeof("via.render.Mesh")) local r = m and m:call("getMesh")
        GI.out[#GI.out + 1] = tostring(r and r:call("get_ResourcePath"))
    end)
    if not ok then GI.out[#GI.out + 1] = "error " .. tostring(e) end
end
return "id " .. tostring(GI.id)
