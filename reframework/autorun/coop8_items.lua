-- coop8_items.lua: village-coop, items lying in the world shared between the two games.
-- RE8 facts (NOTES.md, 2026-11-27): every placed item is an app.Spawn.ItemSpawnInfo in a folder named
-- "<stage>_ItemSet_KeyItem" or "<stage>_ItemSet_ResourceItem_Separetor_NN". A placement only brings out its item
-- (get_isSpawned) when a player comes near, so the two games show different items at the same moment: that is
-- normal. Picking an item up sets get_isCompleted. In the other game requestKill(nil) does the same to a placement
-- that is out (completed, item gone); on one that isn't out yet it does nothing, so the request waits until it is.
-- Some placements roll their item at random (ChooseRandomItem): the same placement can hold 25 bullets in one game
-- and 10 in the other. So a placement is named by its folder and object name, never by the item in it.
-- Rules (Molded Together's, with the owner's "one shared world"):
--   * key items (KeyItem folders, or anything outside the ResourceItem folders: weapons, files...) go to BOTH
--     players: the friend's pickup takes it out of my world and puts it in my inventory, unless I had it before
--     (InventoryManager histories);
--   * supplies (ResourceItem folders): with "Supplies: One shared world" (F9, the default) the friend's pickup takes
--     it out of my world; with "Each your own" both of us can pick it up.
--   * enemy drops and crate contents are left alone (they aren't in ItemSet folders): each game makes its own.
-- Event (coop8_ghost.lua's reliable channel):
--   ipick <placement id> <item id> <count>
-- SAFETY RULE as everywhere: the placements are read from the scene again on every look; nothing cached is touched.

local GEN = (coop8_items_gen or 0) + 1
coop8_items_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_items] " .. tostring(msg)) end end

local POLL_EVERY = 0.5
local PENDING_FOR = 1800     -- s a friend's pickup waits for its placement to come out here

coop8_items = { done = {}, seen = {}, pending = {}, sent = 0, applied = 0, given = 0 }
local I = coop8_items
if coop8_share_supplies == nil then coop8_share_supplies = true end

local function find_all(tn)
    local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local arr = safe(function() return scene:call("findComponents(System.Type)", sdk.typeof(tn)) end)
    return arr and safe(arr.get_elements, arr) or nil
end

local function id_of(info)
    local go = safe(info.call, info, "get_GameObject")
    local name = go and safe(go.call, go, "get_Name")
    local f = go and safe(go.call, go, "get_Folder")
    local fname = f and safe(f.call, f, "get_Name")
    if not (name and fname) then return nil end
    return (fname .. "/" .. name):gsub("%s", "_")
end
local function placed(id) return id and id:find("_ItemSet_") ~= nil end
local function is_supply(id) return id:find("_ItemSet_ResourceItem") ~= nil end

-- all placements now: id -> component
local function placements()
    local out = {}
    for _, c in ipairs(find_all("app.Spawn.ItemSpawnInfo") or {}) do
        local id = id_of(c)
        if placed(id) then out[id] = c end
    end
    return out
end

local function inventory_has(item)
    local im = sdk.get_managed_singleton("app.InventoryManager")
    if not im then return nil end
    local h = safe(im.call, im, "get_histories")
    if h and safe(h.call, h, "Contains", item) == true then return true end
    local inv = safe(im.call, im, "get_activeInventory")
    local n = inv and safe(inv.call, inv, "getTotalStackSize", item, false, false)
    return (n or 0) > 0
end

-- Inventory changes from the friend wait for a safe moment (2026-11-28). Two crashes (c0000005 inside re8.exe)
-- came right after createAndAddItem: copy A 1 ms after a key item was added (2026-11-27 23:34), and copy B 7 ms
-- after a re-sync key item was added while B was still loading its save (2026-11-28 19:03, drop-in test). So the
-- friend's key items are queued and put in (or taken out) one at a time, INV_GAP s apart, on the game's own update
-- (re.on_pre_application_entry "UpdateBehavior", not the draw callback), and only in play with no scene running.
I.inv_queue = I.inv_queue or {}
local INV_GAP = 0.3
local function queue_inv(kind, item, count, why)
    I.inv_queue[#I.inv_queue + 1] = { kind = kind, item = item, count = count or 1, why = why }
end
local function give_now(item, count)
    local im = sdk.get_managed_singleton("app.InventoryManager")
    local ok = im ~= nil and pcall(im.call, im, "createAndAddItem", item, count, 0, 0)
    if ok then I.given = I.given + 1 end
    return ok
end
local function give(item, count)
    if inventory_has(item) then return false end
    queue_inv("ever", item, count, "picked up by the friend")
    return true
end

-- The friend picked up placement `id` (item, count). Returns true when it's settled here.
local function apply(id, item, count, c)
    if not c then return false end
    local key = not is_supply(id)
    if key and item and item ~= 0 then
        if give(item, count or 1) then log("friend's key item " .. id .. " (" .. item .. "): queued for my inventory") end
    elseif not coop8_share_supplies then
        return true                          -- each their own: nothing to do
    end
    if safe(c.call, c, "get_isCompleted") == true then return true end
    if safe(c.call, c, "get_isSpawned") ~= true then return false end      -- not out here yet: wait
    I.done[id] = true                        -- (not sent back)
    local ok = pcall(c.call, c, "requestKill", nil)
    if ok then I.applied = I.applied + 1 log("friend picked up " .. id .. ": gone here too") end
    return ok
end

local last_poll = -100
re.on_frame(function()
    if coop8_items_gen ~= GEN then return end
    local now = os.clock()
    if now - last_poll < POLL_EVERY then return end
    last_poll = now
    pcall(function()
        local all = placements()
        for id, c in pairs(all) do
            local done = safe(c.call, c, "get_isCompleted") == true
            local was = I.seen[id]
            I.seen[id] = done
            -- only a change seen here counts (a placement that comes in already done is a loaded save or a new area)
            if done and was == false and not I.done[id] then
                I.done[id] = true
                if coop8_send_event then
                    local item = safe(c.call, c, "get_spawnItemId") or 0
                    local count = safe(c.call, c, "get_spawnStackNum") or 1
                    coop8_send_event(string.format("ipick %s %d %d", id, item, count))
                    I.sent = I.sent + 1
                    log("picked up " .. id .. " (" .. item .. " x" .. count .. "), told the friend")
                end
            end
        end
        for id, p in pairs(I.pending) do
            if now - p.t > PENDING_FOR then I.pending[id] = nil
            elseif all[id] and apply(id, p.item, p.count, all[id]) then I.pending[id] = nil end
        end
    end)
end)

coop8_resync_providers = coop8_resync_providers or {}
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_items_gen ~= GEN then return nil end
    local out = {}
    for id, c in pairs(placements()) do
        if safe(c.call, c, "get_isCompleted") == true then
            out[#out + 1] = string.format("ipick %s %d %d", id, safe(c.call, c, "get_spawnItemId") or 0, safe(c.call, c, "get_spawnStackNum") or 1)
        end
    end
    return out
end

coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_items_gen ~= GEN then return end
    local id, item, count = text:match("^ipick (%S+) (%d+) (%d+)$")
    if not id then return end
    item, count = tonumber(item), tonumber(count)
    local c = placements()[id]
    if not (c and apply(id, item, count, c)) then I.pending[id] = { item = item, count = count, t = os.clock() } end
end

-- Key items in the inventory (2026-11-28). Placements cover key items lying in the world; this covers the rest:
-- a key item the story hands over (a scene, a body, a combination) and a key item used up on a lock or a puzzle.
-- Every KEY_EVERY s, while in play, the KeyItem-category items of the active inventory are compared with the last
-- look; nothing is sent for a change across a load or an inventory swap (another character's inventory has
-- another address), or in the first SETTLE s after one.
--   ikey + <item id> <count>    gained: the friend gets it too, unless they hold it now
--   ikey = <item id> <count>    re-sync: the friend gets it unless they hold it or ever held it (histories)
--   ikey - <item id>            used up: taken out of the friend's inventory if they still have it
-- Bot test 2026-11-28: Inventory.removeItem(work, false) took key item 2501715407 out of copy B's inventory and
-- createAndAddItem(id, 1, 0, 0) put it back.
local KEYITEM_CAT = 290592539
local KEY_EVERY, SETTLE = 1.0, 5.0
local K = { last = nil, inv = nil, stable_t = nil, expect = {}, t = -100 }
I.keys = K

local function key_items()
    local im = sdk.get_managed_singleton("app.InventoryManager")
    local inv = im and safe(im.call, im, "get_activeInventory")
    local items = inv and safe(inv.call, inv, "get_items")
    local n = items and safe(items.call, items, "get_Count")
    if not n then return nil end
    local out = {}
    for i = 0, n - 1 do
        local it = safe(items.call, items, "get_Item", i)
        local w = it and safe(it.call, it, "get_work")
        if w and safe(w.get_field, w, "ItemCategoryHash") == KEYITEM_CAT then
            local id = safe(w.get_field, w, "ItemID")
            if id then out[id] = (out[id] or 0) + (safe(w.get_field, w, "StackSize") or 1) end
        end
    end
    return out, inv:get_address(), inv, items, n
end

local function remove_key(item)
    local _, _, inv, items, n = key_items()
    if not inv then return false end
    for i = 0, n - 1 do
        local it = safe(items.call, items, "get_Item", i)
        local w = it and safe(it.call, it, "get_work")
        if w and safe(w.get_field, w, "ItemID") == item then
            return pcall(inv.call, inv, "removeItem", w, false)
        end
    end
    return false
end

re.on_frame(function()
    if coop8_items_gen ~= GEN then return end
    local now = os.clock()
    if now - K.t < KEY_EVERY then return end
    K.t = now
    pcall(function()
        local playing = coop8_in_play == nil or coop8_in_play()
        local cur, addr = nil, nil
        if playing then cur, addr = key_items() end
        if not cur then K.last, K.stable_t = nil, nil return end
        if addr ~= K.inv or not K.last or not K.stable_t then
            K.inv, K.last, K.stable_t = addr, cur, K.stable_t or now     -- a new inventory (or back in play): start over
            return
        end
        if now - K.stable_t < SETTLE then K.last = cur return end
        for id, c in pairs(cur) do
            if not K.last[id] then
                if K.expect[id] == "+" then K.expect[id] = nil
                elseif coop8_send_event then coop8_send_event(string.format("ikey + %d %d", id, c)) log("key item " .. id .. " gained, told the friend") end
            end
        end
        for id in pairs(K.last) do
            if not cur[id] then
                if K.expect[id] == "-" then K.expect[id] = nil
                elseif coop8_send_event then coop8_send_event(string.format("ikey - %d", id)) log("key item " .. id .. " used up, told the friend") end
            end
        end
        K.last = cur
    end)
end)

-- re-sync: every key item held now (the friend adds those they never had; nothing is taken away by a re-sync)
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_items_gen ~= GEN then return nil end
    local cur = key_items()
    local out = {}
    for id, c in pairs(cur or {}) do out[#out + 1] = string.format("ikey = %d %d", id, c) end
    return out
end

coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_items_gen ~= GEN then return end
    local op, id, count = text:match("^ikey ([%+%-=]) (%d+) ?(%d*)$")
    if not op then return end
    id = tonumber(id)
    -- (each change is checked again when it is applied: see apply_inv)
    if op == "=" then
        -- re-sync (the friend may have restarted from an older save): only items never held here
        queue_inv("ever", id, tonumber(count) or 1, "re-sync")
    elseif op == "+" then
        -- held now, not "ever held": a key item taken away for a while in place (a section where the story strips
        -- the inventory) and handed back must come back here too. A used-up item isn't handed back by the story.
        queue_inv("now", id, tonumber(count) or 1, "the friend got it")
    else
        queue_inv("remove", id, nil, "the friend used it up")
    end
end

local function apply_inv(q)
    if q.kind == "ever" then
        if inventory_has(q.item) then return end
        K.expect[q.item] = "+"
        log("friend's key item " .. q.item .. " (" .. q.why .. ") added to my inventory, ok=" .. tostring(give_now(q.item, q.count)))
    elseif q.kind == "now" then
        local cur = key_items()
        if not cur or cur[q.item] then return end
        K.expect[q.item] = "+"
        log("friend's key item " .. q.item .. " added to my inventory, ok=" .. tostring(give_now(q.item, q.count)))
    else
        local cur = key_items()
        if not (cur and cur[q.item]) then return end
        K.expect[q.item] = "-"
        log("friend used up key item " .. q.item .. ": taken out here too, ok=" .. tostring(remove_key(q.item)))
    end
end
local inv_t = 0
re.on_pre_application_entry("UpdateBehavior", function()
    if coop8_items_gen ~= GEN or #I.inv_queue == 0 then return end
    local now = os.clock()
    if now - inv_t < INV_GAP then return end
    local okm, ready = pcall(function()
        -- settled (coop8_story.lua: in play 6 s, no chapter change for 10 s), no scene running
        local ok_play = coop8_settled ~= nil and coop8_settled(now) or (coop8_settled == nil and (coop8_in_play == nil or coop8_in_play()))
        return ok_play and not (coop8_event_running and coop8_event_running(now))
    end)
    if not (okm and ready) then return end
    inv_t = now
    local q = table.remove(I.inv_queue, 1)
    local ok, err = pcall(apply_inv, q)
    if not ok then log("inventory change error: " .. tostring(err)) end
end)

log("loaded (generation " .. GEN .. ")")
