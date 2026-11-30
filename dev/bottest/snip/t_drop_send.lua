-- t_drop_send.lua (dev test): our discard goes to the friend. An inventory visit is stood in for: the inventory taken as
-- showing (coop8_items_test_inv_open), the smallest handgun-ammo entry marked the way the question's Yes marks it
-- (isReserveOnRemove, IsHidden), a second entry marked and unmarked again (an entry marked that never leaves the bag,
-- as stacking might), the inventory closing and the first entry going (Inventory.removeItem, as the game removes it on
-- closing). Wants, within 2.5 s of closing: exactly one "idrop <token> <item> <count> <x> <y> <z> <chapter>" with the
-- first entry's count, our place (within 0.5 m) and our chapter.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
if not (coop8_items_drops and coop8_items_chapter) then return "FAIL: no drop functions" end
if not (coop8_friend_pos and coop8_friend_pos()) then return "SKIP: the friend isn't linked (nothing would be sent)" end
local AMMO = 1179972000
local im = sdk.get_managed_singleton("app.InventoryManager")
local inv = im:call("get_activeInventory")
local function ammo_entries()
    local list = {}
    local items = inv:call("get_items")
    for i = 0, items:call("get_Count") - 1 do
        local w = items:call("get_Item", i):call("get_work")
        if w:get_field("ItemID") == AMMO then list[#list + 1] = w end
    end
    table.sort(list, function(a, b) return a:get_field("StackSize") < b:get_field("StackSize") end)
    return list
end
local work, work2, n
local function mark(w, on) w:set_field("<isReserveOnRemove>k__BackingField", on) w:set_field("IsHidden", on) end
local ME = { t0 = os.clock(), sent = {}, stage = -1 }
TDS = ME
-- a fresh slot 3 has one stack: 40 more fill it and make a second (on the game's update, as the mod adds items)
if #ammo_entries() < 2 then
    re.on_pre_application_entry("UpdateBehavior", function()
        if TDS ~= ME or ME.added then return end
        ME.added = true
        pcall(im.call, im, "createAndAddItem", AMMO, 40, 0, 0)
    end)
end
local orig = coop8_send_event
coop8_send_event = function(t)
    if type(t) == "string" and t:find("^idrop ") then ME.sent[#ME.sent + 1] = t end
    return orig(t)
end
local me = sdk.get_managed_singleton("app.PropsManager"):get_field("<Player>k__BackingField"):call("get_Transform"):call("get_Position")
local chapter = coop8_items_chapter()
re.on_frame(function()
    if TDS ~= ME or ME.result then return end
    local t = os.clock() - ME.t0
    if ME.stage == -1 then
        local list = ammo_entries()
        if #list >= 2 then
            work, work2 = list[1], list[2]
            n = work:get_field("StackSize")
            coop8_items_test_inv_open = true
            ME.stage, ME.t0 = 0, os.clock()
        elseif t > 2.0 then
            if coop8_send_event ~= orig then coop8_send_event = orig end
            ME.result = "SKIP: fewer than 2 handgun-ammo entries in our bag, and none could be added"
        end
        return
    end
    if ME.stage == 0 and t > 0.6 then ME.stage = 1 mark(work, true) mark(work2, true) return end
    if ME.stage == 1 and t > 1.2 then ME.stage = 2 mark(work2, false) return end
    if ME.stage == 2 and t > 1.8 then
        ME.stage = 3
        coop8_items_test_inv_open = false
        ME.removed = pcall(inv.call, inv, "removeItem", work, false)
        return
    end
    if t < 4.3 then return end
    coop8_items_test_inv_open = nil
    if coop8_send_event ~= orig then coop8_send_event = orig end
    local s = ME.sent[1] or ""
    local tok, id, cnt, x, y, z, ch = s:match("^idrop (%x+) (%d+) (%d+) (%S+) (%S+) (%S+) (%S+)$")
    local d = tok and math.sqrt((tonumber(x) - me.x) ^ 2 + (tonumber(z) - me.z) ^ 2) or 99
    local ok = ME.removed and #ME.sent == 1 and tonumber(id) == AMMO and tonumber(cnt) == n and d < 0.5 and ch == chapter
    ME.result = (ok and "PASS" or "FAIL") .. string.format(" visit: %d marked and gone, another marked and unmarked: sent %d: %s (want 1, x%d, %.2f m from us, %s)",
        n, #ME.sent, table.concat(ME.sent, " / "), n, d, chapter)
end)
return "running ~5 s: discard a handgun-ammo stack"
