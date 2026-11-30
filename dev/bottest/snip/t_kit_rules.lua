-- t_kit_rules.lua (dev test): your Lei and weapons record (coop8_kit.lua) and Lei / treasures each your own
-- (coop8_items.lua). The record's text form reads back the same; the record has our inventory's section with our Lei
-- now and every weapon we carry; Lei and treasures are each our own, ammo and weapons aren't (ids read in slot 3's area,
-- bot B 2026-11-30: Lei 3196868754, Crystal Fragment 1943719610, handgun ammo 1179972000, LEMI 97158149).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
if not (coop8_kit_state and coop8_kit_parse and coop8_kit_serialize and coop8_items_each_own) then return "FAIL: no kit functions" end
local bad = {}
local rec = { [0] = { money = 1234, weapons = { [97158149] = { levels = { 1, 2, 0, 3 }, parts = { { 555, true }, { 777, false } }, perf = true, att = false } } },
    [2] = { money = 0, weapons = {} } }
local text = coop8_kit_serialize(rec)
if coop8_kit_serialize(coop8_kit_parse(text)) ~= text then bad[#bad + 1] = "text form doesn't read back the same" end
local st = coop8_kit_state()
local inv = sdk.get_managed_singleton("app.InventoryManager"):call("get_activeInventory")
local sec = st.rec and st.rec[st.inv]
if not st.applied then bad[#bad + 1] = "record not following the inventory (applied false)" end
if not sec then bad[#bad + 1] = "no section for inventory " .. tostring(st.inv)
else
    if sec.money ~= inv:call("getMoney") then bad[#bad + 1] = "record money " .. tostring(sec.money) .. " vs " .. tostring(inv:call("getMoney")) end
    local n, missing = 0, {}
    local items = inv:call("get_items")
    for i = 0, items:call("get_Count") - 1 do
        local it = items:call("get_Item", i)
        local tn = it:get_type_definition():get_name()
        if tn == "WeaponGunCore" or tn == "WeaponMeleeCore" then
            n = n + 1
            local id = it:call("get_work"):get_field("ItemID")
            if not sec.weapons[id] then missing[#missing + 1] = tostring(id) end
        end
    end
    if #missing > 0 then bad[#bad + 1] = "weapons not in the record: " .. table.concat(missing, ",") end
end
for id, want in pairs({ [3196868754] = true, [1943719610] = true, [1179972000] = false, [97158149] = false }) do
    if coop8_items_each_own(id) ~= want then bad[#bad + 1] = "each_own(" .. id .. ") ~= " .. tostring(want) end
end
return (#bad == 0 and "PASS" or "FAIL") .. string.format(" record: %s Lei, %d weapons; Lei and treasures each our own, ammo and weapons not; problems: %s",
    tostring(sec and sec.money), sec and (function() local n = 0 for _ in pairs(sec.weapons) do n = n + 1 end return n end)() or 0,
    #bad == 0 and "none" or table.concat(bad, "; "))
