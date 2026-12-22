-- t_key_rules.lua (dev test, audit 2026-12-18): key items from the friend.
--   C4 only a key item, in a sane number, is put in our bag from an "ikey" line (it trusted the id: a weapon put in
--      with createAndAddItem is the 11-30 crash case).
--   C1 a guest's re-sync doesn't send its key items: the world swap keeps the guest's own bag, so the key items of its
--      own playthrough went into the host's bag (the host's world opened out of order). The host's lead.
local out, bad = {}, 0
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = (got == want and "ok   " or "BAD  ") .. what .. ": " .. tostring(got) .. (got == want and "" or " (wanted " .. tostring(want) .. ")")
end
local ok_f, rs = coop8_items_key_ok, coop8_items_resync_keys
if not (ok_f and rs) then return "FAIL coop8_items_key_ok / coop8_items_resync_keys missing" end
-- ok_f(item category value (app.ItemCategory: KeyItem 6), count) -> count to give, or nil
check("a key item, 1", ok_f(6, 1), 1)
check("a key item, 3", ok_f(6, 3), 3)
check("a key item, 5000", ok_f(6, 5000), 30)
check("a key item, 0", ok_f(6, 0), 1)
check("a weapon (category 1)", ok_f(1, 1), nil)
check("Lei (8)", ok_f(8, 100), nil)
check("category unread", ok_f(nil, 1), nil)
check("re-sync keys: host", rs("host"), true)
check("re-sync keys: no roles", rs(nil), true)
check("re-sync keys: guest", rs("guest"), false)
-- (review 2026-12-22) Shadows of Rose's key items stay in her story, the main one's in its own
local I, here = coop8_items, coop8_rose_here
local function comes(rose, line)
    local q = I.inv_queue
    I.inv_queue, coop8_rose_here = {}, function() return rose end
    pcall(function() for _, h in ipairs(coop8_event_handlers) do h(line) end end)
    local n = #I.inv_queue
    I.inv_queue, coop8_rose_here = q, here
    return n
end
if type(here) == "function" then
    check("a key item, both in the main story", comes(false, "ikey + 5 1"), 1)
    check("a key item, both in Rose's", comes(true, "ikey + 5 1 rose"), 1)
    check("used up, both in Rose's", comes(true, "ikey - 5 rose"), 1)
    check("Rose's, we're in the main story", comes(false, "ikey + 5 1 rose"), 0)
    check("the main story's, we're in Rose's", comes(true, "ikey = 5 1"), 0)
end
-- the real category of one of the bot's key items and one of its other items
local im = sdk.get_managed_singleton("app.InventoryManager")
local inv = im and im:call("get_activeInventory")
local items = inv and inv:call("get_items")
local spec = sdk.get_managed_singleton("app.ItemSpecification")
local key, other
for i = 0, (items and items:call("get_Count") or 0) - 1 do
    local w = items:call("get_Item", i):call("get_work")
    local id = w and w:get_field("ItemID")
    if id and id ~= 0 then
        if w:get_field("ItemCategoryHash") == 290592539 then key = key or id else other = other or id end
    end
end
if coop8_items_category and key then check("the bot's key item " .. key .. " read as 6", coop8_items_category(key), 6) end
if coop8_items_category and other then check("the bot's item " .. other .. " not 6", coop8_items_category(other) ~= 6, true) end
return (bad == 0 and "PASS " or "FAIL ") .. (#out - bad) .. "/" .. #out .. (bad > 0 and ("\n" .. table.concat(out, "\n")) or "")
