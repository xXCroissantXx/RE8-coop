-- t_give_rules.lua (dev test): what "Give an item" offers and refuses (coop8_items.lua, 2026-11-30), in a bot in play
-- at slot 3 with its friend linked. Offered: every supply in the bag that a drop may carry, with our total, by name
-- (slot 3's bag: Chem Fluid, Gunpowder, Handgun Ammo, Herb, Rusted Scrap); never a key item, weapon, recipe or treasure
-- (the Crystal Skull). Refused, with nothing queued: more than we have, a treasure, a weapon, none, and anything while
-- the friend isn't linked. A give asked for and not yet taken out counts against what's offered.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
if not (coop8_items_giveable and coop8_items_give and coop8_items) then return "FAIL: no give functions" end
if not (coop8_friend_pos and coop8_friend_pos(os.clock())) then return "SKIP setup: the friend isn't linked" end
local inv = sdk.get_managed_singleton("app.InventoryManager"):call("get_activeInventory")
local function total(id) return inv:call("getTotalStackSize", id, true, false) end
local AMMO, HERB, SKULL, LEMI = 1179972000, 1166469749, 3383820218, 97158149
local bad = {}
local list = coop8_items_giveable()
local by, names = {}, {}
for _, g in ipairs(list) do by[g.id] = g names[#names + 1] = g.name .. " x" .. g.n end
if not by[AMMO] or by[AMMO].n ~= total(AMMO) then bad[#bad + 1] = "handgun ammo not offered with our total" end
if total(HERB) > 0 and not by[HERB] then bad[#bad + 1] = "herb not offered" end
for _, g in ipairs(list) do
    if not coop8_items_shareable(g.id) then bad[#bad + 1] = g.name .. " offered, but it isn't a supply" end
end
if by[SKULL] then bad[#bad + 1] = "a treasure offered" end
if by[LEMI] then bad[#bad + 1] = "a weapon offered" end
for i = 2, #list do if list[i - 1].name > list[i].name then bad[#bad + 1] = "not by name" break end end
-- (the game's own globals swapped for a moment: always put back, review 2026-11-30)
local real = { say = coop8_join_say, pos = coop8_friend_pos, queue = coop8_items.inv_queue }
local asked, before, after = false, by[AMMO] and by[AMMO].n or 0, 0
local ok, err = pcall(function()
    local q0 = #coop8_items.inv_queue
    coop8_join_say = function() end                                 -- (no words on the bot's screen)
    local refused = {
        { AMMO, total(AMMO) + 1, "more than we have" }, { SKULL, 1, "a treasure" }, { LEMI, 1, "a weapon" }, { AMMO, 0, "none" },
    }
    for _, r in ipairs(refused) do
        if coop8_items_give(r[1], r[2]) then bad[#bad + 1] = "gave " .. r[3] end
    end
    coop8_friend_pos = function() return nil end
    if coop8_items_give(AMMO, 1) then bad[#bad + 1] = "gave while the friend wasn't linked" end
    coop8_friend_pos = real.pos
    if #coop8_items.inv_queue ~= q0 then bad[#bad + 1] = "a refused give was queued" end
    -- pending: asked for 2, not yet taken out (the queue held back): the offer shows 2 fewer
    coop8_items.inv_queue = {}
    asked = coop8_items_give(AMMO, 2)
    for _, g in ipairs(coop8_items_giveable()) do if g.id == AMMO then after = g.n end end
    if asked then coop8_items.give_pending[AMMO] = math.max(0, (coop8_items.give_pending[AMMO] or 0) - 2) end
end)
coop8_join_say, coop8_friend_pos, coop8_items.inv_queue = real.say, real.pos, real.queue    -- (the queued give dropped)
coop8_items.give_ver = coop8_items.give_ver + 1                     -- (the offer read again next time)
if not ok then bad[#bad + 1] = "error: " .. tostring(err) end
if not asked then bad[#bad + 1] = "a give of 2 handgun ammo was refused" end
if after ~= before - 2 then bad[#bad + 1] = "offer after asking for 2: " .. after .. " (want " .. (before - 2) .. ")" end
return (#bad == 0 and "PASS" or "FAIL") .. " offered: " .. table.concat(names, ", ") .. "; problems: " .. (#bad == 0 and "none" or table.concat(bad, "; "))
