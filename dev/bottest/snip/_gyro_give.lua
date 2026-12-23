-- _gyro_give.lua (dev only, changes this copy's bag in memory): the Gyrojet pistol and its rockets put in the bag inside
-- the inventory's own update, then the pistol taken in hand. GG.out: what happened.
GG = { step = 0, out = {} }
local im = sdk.get_managed_singleton("app.InventoryManager")
local function id(n)
    for _, t in ipairs({ "app.ObjectNames" }) do
        local td = sdk.find_type_definition(t) local f = td and td:get_field(n)
        if f then return f:get_data(nil) end
    end
end
GG.gun, GG.ammo = GG_GUN or id("ri3115"), GG_AMMO
local function say(s) GG.out[#GG.out + 1] = s end
coop8_bag_jobs.gyro_give = function()
    if GG.step ~= 0 then return end
    GG.step = 1
    local inv = im:call("get_activeInventory")
    if inv:call("getTotalStackSize", GG.gun, false, false) < 1 then say("gun " .. tostring(im:call("createAndAddItem", GG.gun, 1, 0, 0))) end
    if GG.ammo then say("ammo " .. tostring(im:call("createAndAddItem", GG.ammo, 20, 0, 0))) end
end
re.on_application_entry("UpdateBehavior", function()
    if GG.step ~= 1 then return end
    GG.t = GG.t or os.clock() if os.clock() - GG.t < 1.5 then return end
    GG.step = 2
    local ok, e = pcall(function()
        local items = im:call("get_activeInventory"):call("get_items") local gun
        for i = 0, items:call("get_Count") - 1 do local it = items:call("get_Item", i) local w = it:call("get_work")
            if w and w:get_field("ItemID") == GG.gun then gun = it end end
        local u for _, k in ipairs(coop8_elements(B.player():call("get_Components"))) do if k:get_type_definition():get_full_name():find("^app.PlayerUpdater") then u = k end end
        say("equip " .. tostring(gun and u:call("get_playerWeaponChange"):call("requestUseItem", gun, false, false)))
    end)
    if not ok then say("equip error " .. tostring(e)) end
end)
return "gun " .. tostring(GG.gun) .. " ammo " .. tostring(GG.ammo)
