-- coop8_items.lua: village-coop, items lying in the world shared between the two games.
-- RE8 facts (NOTES.md, 2026-11-27): every placed item is an app.Spawn.ItemSpawnInfo in a folder named
-- "<stage>_ItemSet_KeyItem" or "<stage>_ItemSet_ResourceItem_Separetor_NN". A placement only brings out its item
-- (get_isSpawned) when a player comes near, so the two games show different items at the same moment: that is
-- normal. Picking an item up sets get_isCompleted. In the other game requestKill(nil) does the same to a placement
-- that is out (completed, item gone); on one that isn't out yet it does nothing, so the request waits until it is.
-- Some placements roll their item at random (ChooseRandomItem): the same placement can hold 25 bullets in one game
-- and 10 in the other. So a placement is named by its folder and object name, never by the item in it.
-- Rules (Molded Together's, with the owner's "one shared world"):
--   * key items (app.ItemCategory KeyItem: keys, crests, the chain cutter) go to BOTH players: the friend's pickup
--     takes it out of my world, and what it put in their inventory comes into mine (their key-item look, "ikey");
--     weapons, maps, upgrade parts, recipes and hints outside the ResourceItem folders stay each your own (v0.5.3,
--     see handover below);
--   * supplies (ResourceItem folders): with "Supplies: Each your own" (the default since 2026-12-23, owner) both of us can
--     pick it up; with "One shared world" (F9) the friend's pickup takes it out of my world.
--   * Lei and treasures (worth Lei) are always each your own (owner 2026-11-30: "make the players lei balance not
--     shared"): the friend's pickup neither takes one out of my world nor puts it in my bag (coop8_kit.lua keeps our
--     Lei and upgrades across worlds);
--   * enemy drops and crate contents are left alone: each game makes its own (enemy drops come out of the
--     ItemSpawnInfo_EmDrop_NN slots, which are in ItemSet folders: they are left out by name);
--   * what you discard in your inventory goes to the friend: on their ground at your spot when their game can put it
--     there, else in their bag (see "Discarded items go to the friend" at the end).
-- Events (coop8_ghost.lua's reliable channel):
--   ipick <placement id> <item id> <count>
--   ikey ... (key items in the inventory), idrop / idropok (discarded items): see their parts below
-- SAFETY RULE as everywhere: the placements are read from the scene again on every look; nothing cached is touched.

local GEN = (coop8_items_gen or 0) + 1
coop8_items_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_items] " .. tostring(msg)) end end

local POLL_EVERY = 0.5
local PENDING_FOR = 1800     -- s a friend's pickup waits for its placement to come out here

local OLD = coop8_items                  -- a reload keeps the inventory changes still waiting (items on their way back)
coop8_items = { done = {}, seen = {}, pending = {}, sent = 0, applied = 0, given = 0 }
local I = coop8_items
I.inv_queue = OLD and OLD.inv_queue or nil
I.give_pending = OLD and OLD.give_pending or {}       -- gives asked for, not yet taken out of the bag: { [item id] = n }
if coop8_share_supplies == nil then coop8_share_supplies = false end

local function find_all(tn)
    local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local arr = safe(function() return scene:call("findComponents(System.Type)", sdk.typeof(tn)) end)
    return arr and safe(coop8_elements, arr) or nil
end

local function id_of(info)
    local go = safe(info.call, info, "get_GameObject")
    local name = go and safe(go.call, go, "get_Name")
    local f = go and safe(go.call, go, "get_Folder")
    local fname = f and safe(f.call, f, "get_Name")
    if not (name and fname) then return nil end
    return (fname .. "/" .. name):gsub("%s", "_")
end
-- (enemy drops come out of slots in the same folders, ItemSpawnInfo_EmDrop_00..09, each drop in whichever slot was free:
-- the same slot name holds different drops in the two games, so they stay each game's own; bot A 2026-11-30)
-- (Shadows of Rose, 2026-12-22: ItemSpawnInfo_GiftDrop_00..09 are such slots too. Her supplies lie in "..._ItemSet_Resource" and
-- "..._ItemSet_Resource_...", with weapon parts, a shotgun and the RW-Variant Flasks among them: those stay each player's own.)
local function placed(id) return id and id:find("_ItemSet_") ~= nil and not id:find("_EmDrop_") and not id:find("_GiftDrop_") end
local function is_supply(id)
    if id:find("_ItemSet_ResourceItem") then return true end
    return id:find("^c10_[%d_]*ItemSet_Resource") ~= nil and not id:find("_CustomParts") and not id:find("_ReinforcementShard")
        and not id:find("/SpawnInfo_%a+Gun_Ch10")
end
coop8_items_is_supply, coop8_items_placed = is_supply, placed          -- (for the tests)
-- Key items to the game that make their player stronger once used: the four RW-Variant Flasks of Shadows of Rose. Each player
-- finds and uses their own (one used up here would have gone from the friend's bag).
local OWN_KEYS = { [3926554463] = true, [115291557] = true, [99244898] = true, [4283333959] = true }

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
-- friend's key items are queued and put in (or taken out) one at a time, INV_GAP s apart, only in play with no scene
-- running. That wasn't enough: a third one came 11 ms after a key item (bot B, Chapter 3_2, 2026-12-15). What mattered is
-- WHERE the bag is changed: around UpdateBehavior (before or after it) the game crashed within about a hundred changes,
-- releasing an object in whatever came next; inside the inventory's own update (app.InventoryManager.doUpdate) 600 of 600
-- went well, added or taken out (t_bag_stress.py). Making an item without putting it in, and reading the bag, were fine.
-- So every change to a bag is a job run there: coop8_bag_jobs (here and in coop8_kit.lua).
coop8_bag_jobs = coop8_bag_jobs or {}                  -- [script] = function, each run once per update of the inventory
if not coop8_bag_hooked then
    coop8_bag_hooked = true
    local mt = sdk.find_type_definition("app.InventoryManager"):get_method("doUpdate")
    sdk.hook(mt, function() end, function(r)            -- (a void method; never skipped)
        coop8_bag_updating = true                       -- (for the tests)
        for _, job in pairs(coop8_bag_jobs) do pcall(job) end
        coop8_bag_updating = false
        return r
    end)
end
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

-- Lei and treasures (app.ItemCategory Money 8, Treasure 12): each player's own wherever they lie
local OWN_CATS = { [8] = true, [12] = true }
local function each_own(item)
    local s = sdk.get_managed_singleton("app.ItemSpecification")
    local spec = s and item and item ~= 0 and safe(s.call, s, "findItemSpec", item)
    local c = spec and safe(spec.call, spec, "categoryOf")
    local v = c and safe(c.get_field, c, "V")
    return v ~= nil and OWN_CATS[v] == true
end
coop8_items_each_own = each_own      -- (for the tests)
-- An item's app.ItemCategory value (KeyItem 6, Money 8...), or nil.
function coop8_items_category(item)
    local s = sdk.get_managed_singleton("app.ItemSpecification")
    local spec = s and item and item ~= 0 and safe(s.call, s, "findItemSpec", item)
    local c = spec and safe(spec.call, spec, "categoryOf")
    return c and safe(c.get_field, c, "V") or nil
end
-- (audit 2026-12-18) The friend's "ikey" line names the item: only a key item is put in our bag that way, at most
-- KEY_MAX of it (it trusted the id and count: a weapon put in with createAndAddItem is the 11-30 crash case).
-- -> the count to give, or nil. Pure.
local KEY_MAX = 30
function coop8_items_key_ok(cat, count)
    if cat ~= 6 then return nil end
    count = math.floor(tonumber(count) or 1)
    return math.max(1, math.min(KEY_MAX, count))
end
-- A guest's re-sync doesn't send its key items (audit 2026-12-18): the world swap keeps the guest's own bag, so the key
-- items of its own playthrough went into the host's bag ("ever": never held there) and opened the host's world out of
-- order. The host's lead; the key items the guest picks up in the host's world still go over as it gets them. Pure.
function coop8_items_resync_keys(role) return role ~= "guest" end
-- What the friend picked up from a placement that isn't a supply is handed over (put in our bag, and our copy taken
-- out of the world) only when it is a key item (app.ItemCategory KeyItem 6: keys, crests, the chain cutter). Every
-- weapon, map, upgrade part, recipe or hint lying in the world stays each player's own, like Lei and treasures (owner
-- 2026-11-30): a weapon put in the bag with createAndAddItem isn't the game's own pick-up. The friend's game crashed
-- 40 s after the owner's shotgun was put in their bag that way, while firing it; the knife and the first handgun went
-- the same way, and the knife's copy was taken out of the world in the middle of the friend's own pick-up (a freeze).
local KEY_CAT = 6
local function handover(item)           -- true / false, nil when its kind can't be read now (tried again later)
    if not item or item == 0 or OWN_KEYS[item] then return false end
    local s = sdk.get_managed_singleton("app.ItemSpecification")
    local spec = s and safe(s.call, s, "findItemSpec", item)
    if spec and safe(spec.call, spec, "get_itemID") ~= item then return false end     -- (no such item: a stand-in spec)
    local c = spec and safe(spec.call, spec, "categoryOf")
    local v = c and safe(c.get_field, c, "V")
    if v == nil then return nil end
    return v == KEY_CAT
end
coop8_items_handover = handover      -- (for the tests)
-- Is an item of this app.ItemCategory each player's own (a guest loading the host's world keeps their own pick-ups of it:
-- coop8_hostworld_item)? own_key: one of OWN_KEYS. Key items are everyone's; ammo, healing items and materials go by the setting. Pure.
local ALWAYS_OWN = { [1] = true, [3] = true, [5] = true, [7] = true, [8] = true, [9] = true, [10] = true, [11] = true, [12] = true }
function coop8_items_own_kind(cat, own_key, share)
    if own_key then return true end
    if cat == nil or cat == KEY_CAT then return false end
    return ALWAYS_OWN[cat] == true or share ~= true
end
function coop8_items_mine(item) return coop8_items_own_kind(coop8_items_category(item), OWN_KEYS[item] == true, coop8_share_supplies) end
-- Our player examining an item (playtest 2026-12-05). The truck key (st10_ItemSet_KeyItem/
-- SpawnInfo_VillageTrackKeyAndDriver_006) is looked at close up in its drawer before it's taken (GUIManager
-- DetailSearch flow). Both players opened the drawer; the friend took the key while the owner still examined it, and the
-- friend's pick-up took the key out of the owner's world under the examine and put key items in the owner's bag: the
-- owner's game hung in the examine for good. So while our player examines an item, and EXAMINE_GRACE s after (the
-- game finishing its own pick-up), the friend's pick-ups and the changes to our inventory wait.
-- E: the examines' record (last: when one was last seen).
local EXAMINE_GRACE = 2.0
function coop8_items_examine_busy(E, now, examining)
    if examining then E.last = now return true end
    return E.last ~= nil and now - E.last < EXAMINE_GRACE
end
local function examining_now()
    if coop8_items_test_examining ~= nil then return coop8_items_test_examining == true end    -- (for the tests)
    local gm = sdk.get_managed_singleton("app.GUIManager")
    return gm ~= nil and safe(gm.call, gm, "get_isEnableDetailSearchFlow") == true
end
I.examine = {}
local function hands_off(now) return coop8_items_examine_busy(I.examine, now, examining_now()) end
function coop8_items_hands_off(now) return hands_off(now) end           -- (coop8_gimmicks.lua: the drawer it lies in)
-- (audit 2026-12-18) a placement that rolls its item (ChooseRandomItem) can hold Lei here and ammo in the friend's game:
-- our own item is judged too, and Lei / a treasure here stays for us. mine: our placement's item; own: each_own.
function coop8_items_keep_mine(mine, item, own)
    return mine ~= nil and mine ~= 0 and mine ~= item and own(mine) == true
end
-- The friend picked up placement `id` (item, count). Returns true when it's settled here.
local function apply(id, item, count, c)
    if not c then return false end
    if each_own(item) then return true end   -- Lei / a treasure: theirs; ours stays here for us
    -- Nothing while a scene or an event runs here: our player may be picking up this very item (owner 2026-11-30: the
    -- friend's game froze picking up the knife; the owner had just picked up the same one, and its copy was killed in
    -- the friend's game in the middle of their own pick-up). Done once nothing runs (pending, retried); not even the
    -- key item given meanwhile, so a retry never queues it twice.
    if coop8_event_running and coop8_event_running(os.clock()) then return false end
    if hands_off(os.clock()) then return false end           -- our player examining an item (above): after it
    local key = not is_supply(id)
    local ho = key and handover(item)
    if key and ho == nil then return false end               -- its kind not readable now: again later
    if key and not ho then return true end                   -- a weapon, map, part...: each their own
    -- A key item comes into our bag with the friend's key-item look ("ikey +", below: what their bag gained), not from
    -- here: the placement's item can be a bundle the game opens on pick-up (2026-12-05: the truck key's 2328275556 gave
    -- the friend 3219462766 and 13690783; put in the owner's bag as it was, it lay there unopened next to those two).
    if not key and not coop8_share_supplies then
        return true                          -- each their own: nothing to do
    end
    if safe(c.call, c, "get_isCompleted") == true then return true end
    if safe(c.call, c, "get_isSpawned") ~= true then return false end      -- not out here yet: wait
    if coop8_items_keep_mine(safe(c.call, c, "get_spawnItemId"), item, each_own) then return true end
    I.done[id] = true                        -- (not sent back)
    local ok = pcall(c.call, c, "requestKill", nil)
    if ok then I.applied = I.applied + 1 log("friend picked up " .. id .. ": gone here too") end
    return ok
end

-- (audit 2026-12-18) a supply picked up here is sent only with "Supplies: One shared world" set here: a friend set to it
-- took ours out of their world while their pick-ups stayed in ours (one-way). Key items are always sent.
function coop8_items_send_pick(supply, share)
    return not supply or share == true
end
-- a re-sync's line for a placement taken here: the same rule (review 2026-12-21: with "Each your own" here and "One shared
-- world" at the friend's, every rejoin took the supplies we had picked up out of theirs). nil: kept to ourselves. Pure.
function coop8_items_resync_line(id, item, count, supply, share)
    if not coop8_items_send_pick(supply, share) then return nil end
    return string.format("ipick %s %d %d", id, item, count)
end
-- (review 2026-12-21) a load brings other placements: picked up here before it, taken again after, one was never told
coop8_world_forget = coop8_world_forget or {}
coop8_world_forget.items = function(whose)
    if coop8_items_gen ~= GEN then return end
    for _, k in ipairs(whose == "mine" and { "done", "seen" } or { "pending" }) do for id in pairs(I[k]) do I[k][id] = nil end end
end
local last_poll = -100
re.on_frame(function()
    if coop8_items_gen ~= GEN then return end
    local now = os.clock()
    if now - last_poll < POLL_EVERY then return end
    if coop8_in_play and not coop8_in_play() then return end
    last_poll = now
    pcall(hands_off, now)                    -- (keeps the examine record fresh: its grace counts from the examine's end)
    pcall(function()
        local all = placements()
        for id, c in pairs(all) do
            local done = safe(c.call, c, "get_isCompleted") == true
            local was = I.seen[id]
            I.seen[id] = done
            -- only a change seen here counts (a placement that comes in already done is a loaded save or a new area)
            if done and was == false and not I.done[id] then
                I.done[id] = true
                if coop8_send_event and coop8_items_send_pick(is_supply(id), coop8_share_supplies) then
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

-- The world check (coop8_check.lua) asks what this driver would send now for an item placement (its
-- app.Spawn.ItemSpawnInfo component): "ipick ..." for one taken here and shared, false for one each player keeps
-- for their own (Lei, treasures, weapons, maps, parts... and supplies when "Supplies: Each your own" is set) or not
-- taken here, nil for a component that is no placement of ours.
function coop8_items_event_for(c, shared)
    if coop8_items_gen ~= GEN or not c then return nil end
    local id = safe(id_of, c)
    if not id or not placed(id) then return nil end
    if shared then                       -- (only whether it is shared at all, whatever its state: the world check)
        local it = safe(c.call, c, "get_spawnItemId") or 0
        if each_own(it) then return false end
        if is_supply(id) then return coop8_share_supplies == true end
        return handover(it) == true
    end
    if safe(c.call, c, "get_isCompleted") ~= true then return false end
    local item = safe(c.call, c, "get_spawnItemId") or 0
    if each_own(item) then return false end
    if is_supply(id) then
        if not coop8_share_supplies then return false end
    elseif handover(item) ~= true then
        return false
    end
    return string.format("ipick %s %d %d", id, item, safe(c.call, c, "get_spawnStackNum") or 1)
end

coop8_resync_providers = coop8_resync_providers or {}
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_items_gen ~= GEN then return nil end
    local out = {}
    for id, c in pairs(placements()) do
        if safe(c.call, c, "get_isCompleted") == true then
            out[#out + 1] = coop8_items_resync_line(id, safe(c.call, c, "get_spawnItemId") or 0, safe(c.call, c, "get_spawnStackNum") or 1,
                is_supply(id), coop8_share_supplies)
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
-- The story's item box (2026-11-30): when the story takes our things away in place (InventoryManager.moveTo: the bag
-- into our inventory's box, coop8_kit.lua), the key items leave the bag too; that isn't a use-up, and their coming
-- back isn't a gain: each game does it with its own story. Before, B's bag going into its box took the Maiden Crest,
-- the Demon Crest and the Family Photo out of A's bag (t_story_box.py). So a key item gone from the bag and found in
-- the box while the box has just filled up (within BOX_FRESH s: a box the story leaves full after giving things back
-- tells nothing later, review 2026-11-30) is noted as put away (nothing sent), and its coming back is not sent either.
-- The friend using up one of ours that is put away: it goes once ours comes back; their "+" for it adds nothing.
local KEYITEM_CAT = 290592539
local KEY_EVERY, SETTLE, BOX_FRESH = 1.0, 5.0, 5.0
local K = { last = nil, inv = nil, stable_t = nil, expect = {}, t = -100, stored = {}, drop_on_return = {}, box_n = 0, box_rise_t = -100 }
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
            if id and not OWN_KEYS[id] then out[id] = (out[id] or 0) + (safe(w.get_field, w, "StackSize") or 1) end
        end
    end
    return out, inv:get_address(), inv, items, n
end

-- Shadows of Rose's key items are marked as hers in the lines about them ("ikey ... rose")
local function story_mark() return coop8_rose_here ~= nil and coop8_rose_here() == true and " rose" or "" end
-- In The Mercenaries everybody's bag is their own: nothing of it is told, nothing taken (review 2026-12-22: its key items reached
-- the bag of a friend still in the story, and a guest who quit took theirs out of everybody's)
local function own_bag() return coop8_mercs_here ~= nil and coop8_mercs_here() == true end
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
        local playing = (coop8_in_play == nil or coop8_in_play()) and not own_bag()
        local cur, addr = nil, nil
        if playing then cur, addr = key_items() end
        if not cur then K.last, K.stable_t = nil, nil return end
        -- our inventory's box filling up (the story putting our things away)
        local bn = coop8_story_box_count and safe(coop8_story_box_count) or 0
        if bn > K.box_n then K.box_rise_t = now end
        K.box_n = bn
        if addr ~= K.inv or not K.last or not K.stable_t then
            K.inv, K.last, K.stable_t = addr, cur, K.stable_t or now     -- a new inventory (or back in play): start over
            K.stored, K.drop_on_return = {}, {}
            return
        end
        if now - K.stable_t < SETTLE then K.last = cur return end
        for id, c in pairs(cur) do
            if not K.last[id] then
                if K.expect[id] == "+" then K.expect[id] = nil
                elseif K.stored[id] then
                    K.stored[id] = nil
                    log("key item " .. id .. " back from the story's item box: not sent")
                    if K.drop_on_return[id] then
                        K.drop_on_return[id] = nil
                        queue_inv("remove", id, nil, "the friend used it up while ours was put away")
                    end
                elseif coop8_send_event then coop8_send_event(string.format("ikey + %d %d", id, c) .. story_mark()) log("key item " .. id .. " gained, told the friend") end
            end
        end
        local box = nil
        for id in pairs(K.last) do
            if not cur[id] then
                if box == nil then
                    box = (now - K.box_rise_t < BOX_FRESH and coop8_story_box_ids and safe(coop8_story_box_ids)) or {}
                end
                if K.expect[id] == "-" then K.expect[id] = nil
                elseif box[id] then K.stored[id] = true log("key item " .. id .. " put in the story's item box: not sent")
                elseif coop8_send_event then coop8_send_event(string.format("ikey - %d", id) .. story_mark()) log("key item " .. id .. " used up, told the friend") end
            end
        end
        K.last = cur
    end)
end)

-- re-sync: every key item held now (the friend adds those they never had; nothing is taken away by a re-sync)
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_items_gen ~= GEN or own_bag() then return nil end
    local cur = key_items()
    local out = {}
    if not coop8_items_resync_keys(coop8_join_role and coop8_join_role() or nil) then return nil end
    for id, c in pairs(cur or {}) do out[#out + 1] = string.format("ikey = %d %d", id, c) .. story_mark() end
    return out
end

coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_items_gen ~= GEN then return end
    local op, id, count, story = text:match("^ikey ([%+%-=]) (%d+) ?(%d*) ?(%a*)$")
    if not op then return end
    -- (review 2026-12-22: the host's key items of one story went into the bag, and the own save, of a guest playing the other)
    if own_bag() then log("the friend's key item " .. id .. ": each has their own here, not taken") return end
    if (story == "rose") ~= (story_mark() ~= "") then log("the friend's key item " .. id .. " is of the other story: not taken") return end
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
    if q.kind == "gift" or q.kind == "back" then         -- discarded items (see "Discarded items" below)
        if I.apply_gift then I.apply_gift(q) end
        return
    end
    if q.kind == "give" then                             -- one of ours given to the friend (see "Give an item" below)
        if I.apply_give then I.apply_give(q, os.clock()) end
        return
    end
    if q.kind == "ever" or q.kind == "now" then
        local n = coop8_items_key_ok(coop8_items_category(q.item), q.count)
        if not n then log("friend's item " .. q.item .. " (" .. q.why .. ") isn't a key item: not put in the bag") return end
        q.count = n
    end
    if q.kind == "ever" then
        if inventory_has(q.item) then return end
        K.expect[q.item] = "+"
        log("friend's key item " .. q.item .. " (" .. q.why .. ") added to my inventory, ok=" .. tostring(give_now(q.item, q.count)))
    elseif q.kind == "now" then
        local cur = key_items()
        if not cur or cur[q.item] or K.stored[q.item] then return end         -- (ours put away by the story: we have it)
        K.expect[q.item] = "+"
        log("friend's key item " .. q.item .. " added to my inventory, ok=" .. tostring(give_now(q.item, q.count)))
    else
        local cur = key_items()
        if not (cur and cur[q.item]) then
            if K.stored[q.item] then
                K.drop_on_return[q.item] = true
                log("friend used up key item " .. q.item .. ": ours is in the story's item box, it goes when ours comes back")
            end
            return
        end
        K.expect[q.item] = "-"
        log("friend used up key item " .. q.item .. ": taken out here too, ok=" .. tostring(remove_key(q.item)))
    end
end
local inv_t = 0
coop8_bag_jobs.items = function()
    if coop8_items_gen ~= GEN or #I.inv_queue == 0 then return end
    local now = os.clock()
    if now - inv_t < (coop8_items_test_gap or INV_GAP) then return end
    local okm, ready = pcall(function()
        -- settled (coop8_story.lua: in play 6 s, no chapter change for 10 s), no scene running
        local ok_play = coop8_settled ~= nil and coop8_settled(now) or (coop8_settled == nil and (coop8_in_play == nil or coop8_in_play()))
        return ok_play and not (coop8_event_running and coop8_event_running(now)) and not hands_off(now)
    end)
    if not (okm and ready) then return end
    inv_t = now
    local q = table.remove(I.inv_queue, 1)
    local ok, err = pcall(apply_inv, q)
    if not ok then log("inventory change error: " .. tostring(err)) end
end

-- Discarded items go to the friend (2026-11-30, owner: "make the items drop for other players when you hit discard in
-- your inventory like in re7", then "on their ground, else in their bag"). Village lets only ammo be thrown away: the
-- item data's BasicSpec.CanDiscard is true for the Bullet items, false for herbs, materials, weapons, key items and
-- treasures (bot A). The inventory's Discard asks "Discard item?"; at its Yes the entry is marked for removal and
-- hidden, and it goes when the inventory closes (bot B, real keys). The mod only looks: see "Ours" below. Then:
--   idrop <token> <item id> <count> <x> <y> <z> <chapter>   ours: thrown away here, at our feet
--   idropok <token> got                                     theirs, at once: it's theirs to place now
--   idropok <token> ground|bag|back                         theirs, later: on their ground, in their bag, or sent back
-- The friend's game puts it on its ground at our spot with the game's enemy-drop call (ItemSpawnInfoHolder.
-- RequestEnemyDrop, the one a lycan's lei comes out of) when it can: same chapter, the spot within DROP_RANGE m of its
-- player, one area's drop pool loaded and holding an unused one (pools are per area: the village start's holds lei,
-- herbs and materials, no ammo), at most DROP_MAX of ours lying there (the game has 10 drop slots, which its enemies
-- need too). A drop that doesn't come out in OUT_CHECK s is cancelled on its slot (IsRequestEnemyDropCancel,
-- cancelRequestOption, ResetRequestEnemyDropCancel: the slot was free again, bot A; left alone, a drop of an item the
-- pool lacks waited for good) and goes to the bag. The bag: createAndAddItem (as key items are put in) if
-- Inventory.canAddItem says it fits. A full bag or a non-supply goes back to us. A drop the friend never acknowledged
-- comes back after DROP_WAIT s of the friend being there (an older version, a link gone; the time in a loading screen
-- doesn't count); an acknowledged one never comes back by itself (review 2026-11-30: a timed give-back while the
-- friend sat in a long scene gave the item to both). While the friend isn't linked a discard is the game's own.
local DROP_RANGE, DROP_MAX, DROP_WAIT, OUT_CHECK = 30.0, 3, 90, 3.0
local GOT_KEEP, INBOX_GIVEUP = 7200, 3600
local D = coop8_items_drops or {}
coop8_items_drops = D
D.q, D.out, D.seen, D.inbox, D.ours = D.q or {}, D.out or {}, D.seen or {}, D.inbox or {}, D.ours or {}
-- app.ItemCategory values that stay each player's own: Weapon 1, Map 3, CustomParts 5, KeyItem 6, Caseset 7, Money 8,
-- SubWeapon 9, Recipe 10, Hint 11 (read from the game 2026-11-30)
local NOT_SHARED = { [1] = true, [3] = true, [5] = true, [6] = true, [7] = true, [8] = true, [9] = true, [10] = true, [11] = true }
local function spec_of(id)
    local s = sdk.get_managed_singleton("app.ItemSpecification")
    local spec = s and safe(s.call, s, "findItemSpec", id)
    if spec and safe(spec.call, spec, "get_itemID") == id then return spec end
    return nil
end
function coop8_items_shareable(id)
    local spec = spec_of(id)
    if not spec or safe(spec.call, spec, "get_isDummy") == true then return false end
    local c = safe(spec.call, spec, "categoryOf")
    local v = c and safe(c.get_field, c, "V")
    return v ~= nil and not NOT_SHARED[v]
end
local msg_get = nil
function coop8_items_item_name(id)
    local spec = spec_of(id)
    local b = spec and safe(spec.call, spec, "get_basic")
    local g = b and safe(b.call, b, "get_nameMessageID")
    if not msg_get then
        local td = sdk.find_type_definition("via.gui.message")
        msg_get = td and td:get_method("get(System.Guid)")
    end
    local s = g and msg_get and safe(msg_get.call, msg_get, nil, g)
    if type(s) ~= "string" or s == "" then return "item " .. tostring(id) end
    return s
end
local function obj_name(c) return safe(function() return c:call("get_GameObject"):call("get_Name") end) or "" end
-- unused ones of this item in the area's enemy-drop pools (ItemPool_EnemyDrop, ItemPool_EnemyDropTreasure...)
function coop8_items_pool_free(id)
    local n = 0
    for _, pool in ipairs(find_all("app.SpawnInstancePool") or {}) do
        if obj_name(pool):find("^ItemPool_EnemyDrop") then
            local l = safe(pool.call, pool, "getUnUsedInstances", id, nil)
            n = n + ((l and safe(l.call, l, "get_Count")) or 0)
        end
    end
    return n
end
-- one drop holder and one area's drop pool loaded (with two, the free one may not be the one the holder draws from)
local function one_area()
    local holders, pools = find_all("app.ItemSpawnInfoHolder") or {}, 0
    for _, pool in ipairs(find_all("app.SpawnInstancePool") or {}) do if obj_name(pool) == "ItemPool_EnemyDrop" then pools = pools + 1 end end
    return #holders == 1 and pools <= 1
end
-- our total of an item; (true, false): herbs and materials are in the inventory's second part, which (false, false)
-- leaves out (it said 0 herbs with 4 in the bag, bot B)
local function total_of(id)
    local im = sdk.get_managed_singleton("app.InventoryManager")
    local inv = im and safe(im.call, im, "get_activeInventory")
    return inv and safe(inv.call, inv, "getTotalStackSize", id, true, false) or nil
end
local function player_pose()
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local p = pm and safe(pm.get_field, pm, "<Player>k__BackingField")
    local tr = p and safe(p.call, p, "get_Transform")
    return tr and safe(tr.call, tr, "get_Position"), tr and safe(tr.call, tr, "get_Rotation")
end
-- the chapter we stand in: the story's reading (coop8_story.lua; SceneTransitionManager.get_CurrentChapter isn't kept
-- up by in-game chapter changes), that one when the story has none
local function chapter()
    local c = coop8_current_chapter and safe(coop8_current_chapter)
    if c then return tostring(c) end
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    return tostring(stm and safe(stm.call, stm, "get_CurrentChapter") or "-")
end
coop8_items_chapter = chapter              -- (bot tests)
local function say(text)
    log(text)
    if coop8_join_say then pcall(coop8_join_say, text) end
end
-- the answer to something we did ourselves (a give): shown even with co-op messages off (review 2026-11-30: a refused
-- give looked like nothing happened)
local function say_own(text)
    log(text)
    if coop8_join_say then pcall(coop8_join_say, text, true) end
end
-- Parties of up to 4 (2026-12-22): a pickup is told by anybody; a discard or a gift goes to one friend alone (both others
-- took it: two items out of one).
if coop8_ev_words then coop8_ev_words(coop8_ev_any, "ipick ikey idrop idropok") end
local function any_here(now)
    if not coop8_friend_pos then return false end
    return coop8_friend_pos(now) ~= nil or (coop8_any_friend ~= nil and coop8_any_friend(coop8_friend_pos, now) ~= nil)
end
local function name_of(k) return coop8_friend_name and coop8_friend_name(k) or "your friend" end
local function name_first(k) return (name_of(k):gsub("^your friend", "Your friend")) end
local function sent_to(o) return o.to == nil or o.who == (coop8_slot_ids and coop8_slot_ids[o.to]) end      -- (the slot is still theirs)
local function reply(tok, where) if coop8_send_event then coop8_send_event("idropok " .. tok .. " " .. where) end end
local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
-- pickups within r m of `at`: { [object address] = { id, n } }
local function pickups_near(at, r)
    local out = {}
    for _, c in ipairs(find_all("app.InteractItemGet") or {}) do
        local go = safe(c.call, c, "get_GameObject")
        local p = go and safe(function() return go:call("get_Transform"):call("get_Position") end)
        if p and (p.x - at.x) ^ 2 + (p.z - at.z) ^ 2 < r * r and math.abs(p.y - at.y) < 2 then
            local core = safe(c.get_field, c, "ItemCore")
            local w = core and (safe(core.get_field, core, "<work>k__BackingField") or safe(core.call, core, "get_work"))
            out[safe(go.get_address, go) or tostring(go)] = { id = w and safe(w.get_field, w, "ItemID"), n = w and safe(w.get_field, w, "StackSize") }
        end
    end
    return out
end

-- Ours: the discards of one inventory visit. Hooks don't see them: in the real flow (bot B, keys) neither
-- onContextDiscard nor onDiscardDecideDialog ran, nor Inventory.removeItem / removeList when the entry went. What the
-- game does show: at the question's Yes the entry is marked isReserveOnRemove (and IsHidden; our total drops), and when
-- the inventory closes it is gone. So, while the inventory shows (GUIManager.isShowingGUIInventory, read 5 times a
-- second): our totals of the discardable items when it opened, and each entry of one marked for removal; once it has
-- closed, an item's discard is what was marked, at most what really left the bag (stacking or moving marks nothing
-- away: the total stays).
local DISCARD_LOOK = 0.2
local can_discard = {}
local function discardable(id)
    if can_discard[id] == nil then
        local spec = spec_of(id)
        local b = spec and safe(spec.call, spec, "get_basic")
        can_discard[id] = b ~= nil and safe(b.call, b, "get_canDiscard") == true
    end
    return can_discard[id]
end
local function inventory_showing()
    if coop8_items_test_inv_open ~= nil then return coop8_items_test_inv_open end
    local gm = sdk.get_managed_singleton("app.GUIManager")
    return gm ~= nil and safe(gm.call, gm, "isShowingGUIInventory") == true
end

-- The inventory that wouldn't open (playtest 2026-11-30, v0.5.2: the friend "couldn't access his inventory after trying
-- to pick up the knife and trying to join back"). Then the friend's own knife pick-up was cut into by the owner's,
-- handed over as a key item every half second; v0.5.3 stopped handing weapons over, it hasn't been seen since, and the
-- bots can't replay it. So if Tab is pressed in play with no game screen open and the inventory doesn't show 1.5 s
-- later, what decides it goes in the log (at most once a minute): the game's menu restraints, the flows that are on,
-- the active inventory, and ours (a scene, the join, key items waiting). Keyboard only; read-only.
I.inv_key_down = I.inv_key_down or function() return (coop8_split_keys == nil or coop8_split_keys()) and safe(reframework.is_key_down, reframework, 0x09) == true end
-- (2026-12-20) Shift held at the press: Shift+Tab is Steam's overlay shortcut, and Shift is the game's sprint; the bots
-- showed the overlay coming up and every Tab after it going to the overlay, not the game
I.inv_shift_down = I.inv_shift_down or function() return (coop8_split_keys == nil or coop8_split_keys()) and safe(reframework.is_key_down, reframework, 0x10) == true end
local function inv_diag(now)
    local gm = sdk.get_managed_singleton("app.GUIManager")
    local im = sdk.get_managed_singleton("app.InventoryManager")
    local lr = gm and safe(gm.call, gm, "get_lockRestrains")
    local rs = {}
    local entries = lr and safe(lr.get_field, lr, "_entries")
    for _, e in ipairs(entries and safe(coop8_elements, entries) or {}) do
        local k, v = safe(e.get_field, e, "key"), safe(e.get_field, e, "value")
        if k ~= nil and k ~= 0 then rs[#rs + 1] = tostring(k) .. "=" .. tostring(v) end
    end
    local flows = {}
    for _, f in ipairs({ "InGame", "Event", "System", "Fade", "IgnoreNoMenu", "Grapple", "GameIntent", "ConsecutiveEvent",
        "DetailSearch", "ShopEvent", "Ending" }) do
        if gm and safe(gm.call, gm, "get_isEnable" .. f .. "Flow") == true then flows[#flows + 1] = f end
    end
    local name = im and safe(im.call, im, "getActiveInventoryName")
    if type(name) == "userdata" then name = safe(name.get_field, name, "V") end   -- (an app.InventoryName.Value: V 0 = Ethan's)
    local held, lock = coop8_items_inv_hold_state()
    -- (playtest 2026-12-19: 5 times, nothing above held it) what the player was doing: the clip of each motion layer
    -- (bank:motion id), e.g. a reload or a knife swing the game won't open the inventory over
    local clips = {}
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local p = pm and safe(pm.get_field, pm, "<Player>k__BackingField")
    local mo = p and safe(p.call, p, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    for i = 0, math.min(3, (mo and safe(mo.call, mo, "getLayerCount") or 0) - 1) do
        local l = safe(mo.call, mo, "getLayer", i)
        if l then clips[#clips + 1] = tostring(safe(l.call, l, "get_MotionBankID")) .. ":" .. tostring(safe(l.call, l, "get_MotionID")) end
    end
    return string.format("Shift held %s; restraints %s [%s]; flows on: %s; open screen %s; inventory %s, tab change forbidden %s; player's hold %s/%s; clips %s; ours: scene %s, settled %s, join %s, key items waiting %d",
        tostring(I.inv_shift_at), tostring(lr and safe(lr.call, lr, "get_Count")), table.concat(rs, " "), table.concat(flows, ","),
        tostring(gm and safe(gm.call, gm, "get_isOpen")), tostring(name), tostring(im and safe(im.call, im, "get_isForbidInventoryTabChange")),
        tostring(held), tostring(lock), table.concat(clips, " "),
        tostring(coop8_event_running and coop8_event_running(now)), tostring(coop8_settled and coop8_settled(now)),
        tostring(coop8_join_role and coop8_join_role()), #(I.inv_queue or {}))
end
local inv_key = { was = false, due = nil, seen = false }
re.on_frame(function()
    if coop8_items_gen ~= GEN then return end
    local now = os.clock()
    local down = I.inv_key_down() == true
    local K = inv_key
    if down and not K.was and not K.due then
        local gm = sdk.get_managed_singleton("app.GUIManager")
        if (coop8_in_play == nil or coop8_in_play()) and not inventory_showing() and not (gm and safe(gm.call, gm, "get_isOpen") == true) then
            K.due, K.seen, I.inv_shift_at = now + 1.5, false, I.inv_shift_down() == true
        end
    end
    K.was = down
    if K.due then
        if inventory_showing() then K.seen = true end
        if now >= K.due then
            K.due = nil
            if not K.seen and now - (I.inv_diag_t or -100) >= 60 then
                I.inv_diag_t = now
                local ok, d = pcall(inv_diag, now)
                I.inv_diag_last = ok and d or ("error: " .. tostring(d))
                log("Tab pressed in play, no inventory 1.5 s later: " .. I.inv_diag_last)
            end
        end
    end
end)
-- (playtest 2026-12-05) The game can hold the inventory shut through the player's restraint (app.PlayerCoreBase:
-- restrainInventoryCounter, raised by requestForbidOpenInventory and lowered by requestAcceptOpenInventory, or its
-- lockRestrainInventory). The friend's knife tutorial did, for good: the mod had broken its crate before the friend's
-- knife could (coop8_gimmicks_crate_shared), and the game puts the hold back at every load. So in the village
-- (Chapter2_1, the knife tutorial's chapter), once the knife is ours, a hold that has lasted INV_HELD_FOR s of plain
-- play is let go, once per hold (a tutorial that ends later only finds the count at 0 already).
local INV_HELD_FOR, KNIFE_ID = 20, 2292458104
-- (shared: coop8_carry.lua asks too. Not set up yet, right after a load, get_characterCore throws inside the game:
-- get_hasReferences says so first)
function coop8_player_core()
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local p = pm and safe(pm.get_field, pm, "<Player>k__BackingField")
    local cs = p and safe(p.call, p, "get_Components")
    for _, c in ipairs(cs and safe(coop8_elements, cs) or {}) do
        local td = safe(c.get_type_definition, c)
        if td and td:get_method("get_characterCore") then
            if td:get_method("get_hasReferences") and safe(c.call, c, "get_hasReferences") ~= true then return nil end
            return safe(c.call, c, "get_characterCore")
        end
    end
    return nil
end
local player_core = coop8_player_core
-- the player's hold on the inventory: the restraint count and the lock (nil, nil with no player)
function coop8_items_inv_hold_state()
    local core = player_core()
    if not core then return nil, nil end
    return safe(core.call, core, "get_restrainInventoryCounter"), safe(core.call, core, "get_lockRestrainInventory") == true
end
-- H: this hold's record. True once, when the hold (held) has lasted INV_HELD_FOR s of plain play where it's ours to
-- let go (ok); time out of plain play doesn't count.
function coop8_items_inv_hold_due(H, now, held, plain, ok)
    if not held then H.since, H.done = nil, nil return false end
    if not (plain and ok) then H.since = nil return false end
    if H.done then return false end
    H.since = H.since or now
    if now - H.since < INV_HELD_FOR then return false end
    H.done = true
    return true
end
-- (playtest 2026-12-19) Never while our player holds a story prop: the handcuff chase holds the inventory shut too, and
-- the hold was let go mid-chase.
function coop8_items_hold_letgo_ok(holding_prop) return holding_prop ~= true end
local function plain_play(now)
    if coop8_in_play and not coop8_in_play() then return false end
    if coop8_settled and not coop8_settled(now) then return false end
    if coop8_event_running and coop8_event_running(now) then return false end
    local gm = sdk.get_managed_singleton("app.GUIManager")
    if not gm or safe(gm.call, gm, "get_isOpen") == true or safe(gm.call, gm, "get_isEnableInGameFlow") ~= true then return false end
    for _, f in ipairs({ "Event", "Grapple", "GameIntent", "ConsecutiveEvent", "DetailSearch", "ShopEvent", "Ending", "Fade" }) do
        if safe(gm.call, gm, "get_isEnable" .. f .. "Flow") == true then return false end
    end
    return true
end
I.inv_hold = I.inv_hold or {}
local hold_t = 0
re.on_frame(function()
    if coop8_items_gen ~= GEN then return end
    local now = os.clock()
    if now - hold_t < 1 then return end
    hold_t = now
    -- (only once the game has settled after a load: for its first ~5 s the player's core isn't set, and asking for it
    -- put a NullReferenceException in the log every second, bot A 2026-12-05; the hold only counts in plain play anyway)
    if coop8_settled and not coop8_settled(now) then return end
    local core = player_core()
    if not core then return end
    local n = safe(core.call, core, "get_restrainInventoryCounter") or 0
    local lock = safe(core.call, core, "get_lockRestrainInventory") == true
    local held = n > 0 or lock
    local plain = held and plain_play(now)
    local ok = held and chapter() == "Chapter2_1" and (total_of(KNIFE_ID) or 0) > 0
        and coop8_items_hold_letgo_ok(coop8_weapons_holding_prop and coop8_weapons_holding_prop() == true)
    if coop8_items_inv_hold_due(I.inv_hold, now, held, plain, ok) then
        for _ = 1, n do safe(core.call, core, "requestAcceptOpenInventory") end
        if lock then safe(core.call, core, "disableLockRestrainInventory") end
        log(string.format("the game held the inventory shut for %d s of play (restraint %d, lock %s): let go", INV_HELD_FOR, n,
            tostring(lock)))
    end
end)
local function bag_entries()
    local im = sdk.get_managed_singleton("app.InventoryManager")
    local inv = im and safe(im.call, im, "get_activeInventory")
    local items = inv and safe(inv.call, inv, "get_items")
    local out = {}
    for i = 0, (items and safe(items.call, items, "get_Count") or 0) - 1 do
        local core = safe(items.call, items, "get_Item", i)
        local w = core and (safe(core.get_field, core, "<work>k__BackingField") or safe(core.call, core, "get_work"))
        if w then out[#out + 1] = w end
    end
    return out
end
D.visit = D.visit or { open = false, look_t = 0 }
local function discard_steps(now)
    local V = D.visit
    if now - V.look_t < DISCARD_LOOK then return end
    V.look_t = now
    local showing = inventory_showing()
    if showing then
        if not V.open then
            V.open, V.start, V.marked, V.seen = true, {}, {}, {}
            for _, w in ipairs(bag_entries()) do
                local id = safe(w.get_field, w, "ItemID")
                if id and discardable(id) and V.start[id] == nil then V.start[id] = total_of(id) or 0 end
            end
        end
        for _, w in ipairs(bag_entries()) do
            local id = safe(w.get_field, w, "ItemID")
            if id and discardable(id) and safe(w.get_field, w, "<isReserveOnRemove>k__BackingField") == true then
                local key = safe(w.get_address, w) or tostring(w)
                if not V.seen[key] then
                    V.seen[key] = true
                    V.marked[id] = (V.marked[id] or 0) + (safe(w.get_field, w, "StackSize") or 0)
                end
            end
        end
        V.closed_t = nil
    elseif V.open then
        V.closed_t = V.closed_t or now
        if now - V.closed_t < 0.4 then return end           -- (the marked entries go as it closes)
        for id, n in pairs(V.marked) do
            local gone = (V.start[id] or 0) - (total_of(id) or 0)
            n = math.min(n, gone)
            if n > 0 then D.q[#D.q + 1] = { id = id, n = n, t = now } end
        end
        V.open, V.start, V.marked, V.seen, V.closed_t = false, nil, nil, nil, nil
    end
end
local function send_drop(d, now)
    local p = player_pose()
    if not p then return end
    local tok = string.format("%x%04x", os.time() % 0x10000000, math.random(0, 0xFFFF))
    local line = string.format("idrop %s %d %d %.2f %.2f %.2f %s", tok, d.id, d.n, p.x, p.y, p.z, chapter())
    if coop8_join_allows and not coop8_join_allows(line) then return end
    local to = coop8_nearest_friend and coop8_nearest_friend(now, p.x, p.y, p.z) or nil
    D.out[tok] = { id = d.id, n = d.n, t = now, last = now, waited = 0, got = false, to = to, who = to and coop8_slot_ids[to] }
    coop8_send_event(coop8_to and coop8_to(to, line) or line)
    say(string.format("%s x%d: dropped for %s", coop8_items_item_name(d.id), d.n, name_of(to)))
end

-- Give an item (2026-11-30; the owner: "probe for the item box and see about the sync"). Village has no item box a
-- player opens (its boxes are the story's: coop8_kit.lua), so the co-op menu's "Give an item" page hands our supplies
-- over instead: one of them goes to the friend's bag. What may be given is what a drop may carry (coop8_items_shareable:
-- ammo, healing items, crafting materials), less treasures (each your own). It is taken out of our bag on the game's
-- update (Inventory.reduceItem(id, n): takes up to n, a whole stack goes; bot B 2026-11-30), and only what really left
-- is sent, as a drop whose chapter is "give": the friend's game puts it straight in its bag (a game before v0.5 does the
-- same, as with a drop from another chapter); a full bag sends it back. The answers and the give-back are the drops'.
-- Nothing is taken while the friend isn't linked.
local GIVE_CH = "give"
local TREASURE = 12
local function giveable(id)
    if not coop8_items_shareable(id) then return false end
    local spec = spec_of(id)
    local c = spec and safe(spec.call, spec, "categoryOf")
    return (c and safe(c.get_field, c, "V")) ~= TREASURE
end
-- (to: the friend's slot, nil: any)
local function linked(now, to) return coop8_send_event ~= nil and (to and coop8_friend_pos ~= nil and coop8_friend_pos(now, to) ~= nil or not to and any_here(now)) end
-- what we can give now: { { id, n, name }... } by name (n: our total less gives on their way out); read again at most
-- every GIVE_LOOK s (the F9 menu builds its page every frame) and after every give asked for
local GIVE_LOOK = 0.25
I.give_ver = 0
function coop8_items_giveable()
    local now = os.clock()
    if I.give_list and now - I.give_list.t < GIVE_LOOK and now >= I.give_list.t and I.give_list.ver == I.give_ver then return I.give_list.out end
    local seen, out = {}, {}
    for _, w in ipairs(bag_entries()) do
        local id = safe(w.get_field, w, "ItemID")
        if id and not seen[id] then
            seen[id] = true
            if giveable(id) then
                local n = (total_of(id) or 0) - (I.give_pending[id] or 0)
                if n > 0 then out[#out + 1] = { id = id, n = n, name = coop8_items_item_name(id) } end
            end
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    I.give_list = { t = now, ver = I.give_ver, out = out }
    return out
end
-- ask to give n of item id (taken out on the game's update) to friend `to` (nil: the nearest); false, with a message, when
-- it can't be
function coop8_items_give(id, n, to)
    local name = coop8_items_item_name(id)
    local at = player_pose()
    to = to or (coop8_nearest_friend and at and coop8_nearest_friend(os.clock(), at.x, at.y, at.z)) or nil
    if not linked(os.clock(), to) then say_own(name_first(to) .. " isn't connected") return false end
    n = math.floor(tonumber(n) or 0)
    local have = (total_of(id) or 0) - (I.give_pending[id] or 0)
    if n < 1 or not giveable(id) or have < n then say_own(string.format("You can't give %s x%d", name, n)) return false end
    I.give_pending[id] = (I.give_pending[id] or 0) + n
    I.give_ver = I.give_ver + 1
    I.inv_queue[#I.inv_queue + 1] = { kind = "give", item = id, count = n, why = "a gift", to = to, who = to and coop8_slot_ids[to] }
    say_own(string.format("Giving %s x%d to %s...", name, n, name_of(to)))
    return true
end
I.apply_give = function(q, now)
    I.give_pending[q.item] = math.max(0, (I.give_pending[q.item] or 0) - q.count)
    I.give_ver = I.give_ver + 1
    local name = coop8_items_item_name(q.item)
    if not linked(now, q.to) or not sent_to(q) then say_own(name_first(q.to) .. " isn't connected: " .. name .. " stays with you") return end
    local p = player_pose()
    if not p then say_own("Couldn't give " .. name .. " right now: it stays with you") return end
    local tok = string.format("%x%04x", os.time() % 0x10000000, math.random(0, 0xFFFF))
    local function line(n) return string.format("idrop %s %d %d %.2f %.2f %.2f %s", tok, q.item, n, p.x, p.y, p.z, GIVE_CH) end
    if coop8_join_allows and not coop8_join_allows(line(q.count)) then say_own("Not while joining: " .. name .. " stays with you") return end
    local im = sdk.get_managed_singleton("app.InventoryManager")
    local inv = im and safe(im.call, im, "get_activeInventory")
    local before = total_of(q.item) or 0
    local want = math.min(q.count, before)
    if not inv or want < 1 then say_own(name .. ": none left to give") return end
    pcall(inv.call, inv, "reduceItem(System.UInt32, System.Int32, System.Boolean, System.Boolean)", q.item, want, false, false)
    local gone = math.min(want, before - (total_of(q.item) or 0))
    if gone < 1 then say_own("Couldn't take " .. name .. " out of your bag") return end
    D.out[tok] = { id = q.item, n = gone, t = now, last = now, waited = 0, got = false, give = true, to = q.to, who = q.who }
    coop8_send_event(coop8_to and coop8_to(q.to, line(gone)) or line(gone))
    I.gave = (I.gave or 0) + 1
    say_own(string.format("%s x%d: on its way to %s", name, gone, name_of(q.to)))
end
-- Does a discard / gift of ours the friend's game hasn't taken come back to our bag (audit 2026-12-18)? After `wait` s
-- with the friend here, or ABSENT_BACK s with the friend gone (it waited only while the friend was here: with a friend
-- who never came back it was lost). Cost: a friend who took it and whose answer was lost, gone 2 minutes, has a copy too.
local ABSENT_BACK = 120
function coop8_items_out_back(got, waited, absent, wait)
    if got then return false end
    return (waited or 0) > wait or (absent or 0) > ABSENT_BACK
end
local function send_steps(now)
    discard_steps(now)
    for i = #D.q, 1, -1 do
        local d = D.q[i]
        table.remove(D.q, i)
        if any_here(now) and coop8_send_event and coop8_items_shareable(d.id) then send_drop(d, now) end
    end
    local wait = coop8_items_test_drop_wait or DROP_WAIT
    for tok, o in pairs(D.out) do
        local present = coop8_friend_pos and coop8_friend_pos(now, o.to) ~= nil and sent_to(o)
        if present then o.waited = (o.waited or 0) + math.max(0, now - (o.last or now))
            o.absent = nil
        else o.absent = (o.absent or 0) + math.max(0, now - (o.last or now)) end
        o.last = now
        if coop8_items_out_back(o.got, o.waited, o.absent, wait) then
            D.out[tok] = nil
            I.inv_queue[#I.inv_queue + 1] = { kind = "back", item = o.id, count = o.n, why = "your friend's game didn't take it", give = o.give }
        elseif o.got and now - o.t > GOT_KEEP then
            D.out[tok] = nil                  -- theirs: it was acknowledged, and nothing more came
        end
    end
end

-- Theirs: on our ground when we can, else in our bag (see the top of this part).
local RequestEnemyDrop = nil
local function put_on_ground(e, rot)
    local holder = (find_all("app.ItemSpawnInfoHolder") or {})[1]
    if not holder then return false end
    if not RequestEnemyDrop then
        for _, m in ipairs(holder:get_type_definition():get_methods()) do
            if m:get_name() == "RequestEnemyDrop" and m:get_num_params() == 9 then RequestEnemyDrop = m end
        end
    end
    if not RequestEnemyDrop then return false end
    local at = Vector3f.new(e.x, e.y + 0.05, e.z)
    rot = rot or Quaternion.new(1, 0, 0, 0)
    -- (it goes through ChooseEnemyDrop too, which keeps its item: let through, not held as an enemy's pick, below)
    local XA = coop8_items_edrops
    if XA and XA.allow then XA.allow[#XA.allow + 1] = { x = e.x, z = e.z, t = os.clock() } end
    local ok, h = pcall(RequestEnemyDrop.call, RequestEnemyDrop, holder, e.id, e.n, at, rot, at, rot, false, 0.0, false)
    return ok and h ~= nil
end
-- the drop slot (ItemSpawnInfo_EmDrop_NN) still waiting with our item at our spot: its request taken back
local function cancel_drop(o)
    local n = 0
    for _, s in ipairs(find_all("app.Spawn.ItemSpawnInfo") or {}) do
        local go = safe(s.call, s, "get_GameObject")
        local p = go and safe(function() return go:call("get_Transform"):call("get_Position") end)
        if obj_name(s):find("_EmDrop_") and safe(s.get_field, s, "RequestDropItemID") == o.id and safe(s.call, s, "get_isReserveSpawn") == true
            and p and (p.x - o.at.x) ^ 2 + (p.z - o.at.z) ^ 2 < 1.0 then
            pcall(s.set_field, s, "IsRequestEnemyDropCancel", true)
            pcall(s.call, s, "cancelRequestOption")
            pcall(s.call, s, "ResetRequestEnemyDropCancel")
            n = n + 1
        end
    end
    return n
end
local function take_drop(tok, e, now)
    local name = coop8_items_item_name(e.id)
    if e.n < 1 or e.n > 9999 or not coop8_items_shareable(e.id) then
        log(string.format("friend's drop %s: %s x%d isn't a supply: sent back", tok, name, e.n))
        reply(tok, "back")
        return
    end
    if e.ch == GIVE_CH then                  -- given to us: straight to the bag
        I.inv_queue[#I.inv_queue + 1] = { kind = "gift", item = e.id, count = e.n, token = tok, why = "the friend's gift", give = true }
        return
    end
    local p, rot = player_pose()
    local near = p ~= nil and (p.x - e.x) ^ 2 + (p.y - e.y) ^ 2 + (p.z - e.z) ^ 2 <= DROP_RANGE * DROP_RANGE
    local can = coop8_items_test_force_ground or (one_area() and coop8_items_pool_free(e.id) > 0)
    if near and e.ch == chapter() and count(D.ours) < DROP_MAX and can then
        local at = { x = e.x, y = e.y, z = e.z }
        local before = pickups_near(at, 0.8)
        if put_on_ground(e, rot) then
            D.ours[tok] = { id = e.id, n = e.n, at = at, t = now, before = before, out = nil }
            log(string.format("friend's drop %s: %s x%d asked for on our ground at %.1f %.1f %.1f", tok, name, e.n, e.x, e.y, e.z))
            return
        end
    end
    I.inv_queue[#I.inv_queue + 1] = { kind = "gift", item = e.id, count = e.n, token = tok, why = "the friend's discard" }
end
-- our drop out on the ground: a pickup at the spot that wasn't there before, with the item and count
local function came_out(o)
    for addr, it in pairs(pickups_near(o.at, 0.8)) do
        if not o.before[addr] and it.id == o.id and (it.n == nil or it.n == o.n) then return addr end
    end
    return nil
end
local function ground_steps(now)
    for tok, o in pairs(D.ours) do
        if not o.out then
            local addr = came_out(o)
            if addr then
                o.out, o.look_t = addr, now
                reply(tok, "ground")
                say(string.format("Your friend dropped %s x%d: it's on the ground where they were", coop8_items_item_name(o.id), o.n))
            elseif now - o.t > OUT_CHECK then
                local n = cancel_drop(o)
                addr = came_out(o)                -- (it may have come out just now)
                if addr then
                    o.out, o.look_t = addr, now
                    reply(tok, "ground")
                else
                    D.ours[tok] = nil
                    log(string.format("friend's drop %s didn't come out on the ground (%d request(s) taken back): to the bag", tok, n))
                    I.inv_queue[#I.inv_queue + 1] = { kind = "gift", item = o.id, count = o.n, token = tok, why = "the friend's discard" }
                end
            end
        elseif now - o.look_t > 1.0 then
            o.look_t = now
            if not pickups_near(o.at, 0.8)[o.out] then D.ours[tok] = nil end      -- picked up (or the area went)
        end
    end
end
local function settled(now)
    local ok_play = (coop8_settled ~= nil and coop8_settled(now)) or (coop8_settled == nil and (coop8_in_play == nil or coop8_in_play()))
    return ok_play and not (coop8_event_running and coop8_event_running(now))
end
local function inbox_steps(now)
    if next(D.inbox) == nil then return end
    local ready = settled(now)
    for tok, e in pairs(D.inbox) do
        if ready then
            D.inbox[tok] = nil
            local ok, err = pcall(take_drop, tok, e, now)
            if not ok then log("friend's drop error: " .. tostring(err)) reply(tok, "back") end
        elseif now - e.t > INBOX_GIVEUP then
            D.inbox[tok] = nil
            reply(tok, "back")
        end
    end
end
-- room in our bag for n of the item (Inventory.canAddItem: Put 0 / Integration 1 fit; IntegrationAndNoPut 2, NoPut 3,
-- LimitOver 4 don't). createAndAddItem itself takes anything (it made a 3000-bullet stack on bot B).
local function fits(id, n)
    if coop8_items_test_full then return false end
    local im = sdk.get_managed_singleton("app.InventoryManager")
    local inv = im and safe(im.call, im, "get_activeInventory")
    local w = safe(sdk.create_instance, "app.ItemCore.InstanceWork")
    if not (inv and w) then return true end
    w = w:add_ref()
    safe(w.call, w, ".ctor")
    pcall(w.set_field, w, "ItemID", id)
    pcall(w.set_field, w, "StackSize", n)
    local spec = spec_of(id)
    local c = spec and safe(spec.call, spec, "categoryOf")
    local h = c and safe(c.get_field, c, "H")
    if h then pcall(w.set_field, w, "ItemCategoryHash", h) end
    local r = safe(inv.call, inv, "canAddItem", w, false)
    local v = r and safe(function() return r:call("get_value"):get_field("V") end)
    if v == nil then return true end
    return v == 0 or v == 1
end
I.apply_gift = function(q)
    local name = coop8_items_item_name(q.item)
    if q.kind == "back" then
        -- (ours coming back: put in even past the bag's room; losing it would be worse than a full stack)
        give_now(q.item, q.count)
        local text = string.format("%s x%d came back to you: %s", name, q.count, q.why)
        if q.give then say_own(text) else say(text) end
        return
    end
    local what = q.give and "gave you" or "dropped"
    if not fits(q.item, q.count) then
        reply(q.token, "back")
        say(string.format("Your friend %s %s x%d, but your bag is full: it went back to them", what, name, q.count))
        return
    end
    local before = total_of(q.item) or 0
    give_now(q.item, q.count)
    local got = (total_of(q.item) or 0) - before
    reply(q.token, got > 0 and "bag" or "back")
    if got > 0 then say(string.format("Your friend %s %s x%d: it's in your bag", what, name, q.count)) end
end
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_items_gen ~= GEN then return end
    local tok, id, n, x, y, z, ch = text:match("^idrop (%x+) (%d+) (%d+) (%-?[%d%.]+) (%-?[%d%.]+) (%-?[%d%.]+) (%S+)$")
    if tok then
        if D.seen[tok] then return end
        D.seen[tok] = true
        reply(tok, "got")                    -- ours to place from now on: the friend's game won't take it back
        D.inbox[tok] = { id = tonumber(id), n = tonumber(n), x = tonumber(x), y = tonumber(y), z = tonumber(z), ch = ch, t = os.clock() }
        return
    end
    local otok, where = text:match("^idropok (%x+) (%a+)$")
    if not otok then return end
    local o = D.out[otok]
    if not o then return end                -- not ours, or answered already
    if where == "got" then o.got = true return end
    D.out[otok] = nil
    local name = coop8_items_item_name(o.id)
    if where == "back" then
        I.inv_queue[#I.inv_queue + 1] = { kind = "back", item = o.id, count = o.n, why = o.give and "your friend's bag is full" or "your friend couldn't take it", give = o.give }
    elseif where == "ground" then say(string.format("%s x%d: on your friend's ground, where you dropped it", name, o.n))
    else say(string.format("%s x%d: in your friend's bag", name, o.n)) end
end
re.on_frame(function()
    if coop8_items_gen ~= GEN then return end
    local now = os.clock()
    local ok, err = pcall(send_steps, now)              -- (the inventory is looked at 5 times a second in there)
    if not ok and now - (D.err_t or -100) > 10 then D.err_t = now log("discard send error: " .. tostring(err)) end
    if next(D.inbox) == nil and next(D.ours) == nil then return end
    ok, err = pcall(inbox_steps, now)
    if not ok then log("friend's drop error: " .. tostring(err)) end
    ok, err = pcall(ground_steps, now)
    if not ok then log("ground drop error: " .. tostring(err)) end
end)

-- Matching enemy drops (owner 2026-12-19: "sometimes an enemy would drop lei for my friend and then it would be scrap
-- for me can those match?" - each picks up their own copy). An enemy's drop is picked by each game for its own player's
-- bag (bot B, a lycan's death: ItemSpawnInfoHolder.RequestEnemyDrop(request), then ChooseEnemyDrop(request, inventory,
-- ref item, ref count) picks from the drop table, "2-1_Lyacan"; the pick isn't on the request, so it can't be swapped
-- there). So the host's game picks, and tells where its drop came out; a guest's game, with the friend there, skips its
-- own pick (ChooseEnemyDrop answers false: nothing comes out, bot B) and drops the host's item at its own enemy's spot
-- with the 9-argument RequestEnemyDrop (the discards' way: only an item its area's drop pool holds). With no word from
-- the host in EDROP_WAIT s (the enemy not out there) or the item not in our pool, our game rolls its own after all
-- (RequestEnemyDrop(table name, ...), which goes through ChooseEnemyDrop again: let through by its spot).
--   edrop <item id> <count> <x> <y> <z>     the host's: an enemy's drop came out there (the enemy's spot)
local EDROP_R, EDROP_WAIT, EDROP_PAIR, EDROP_KEEP, EDROP_LOOK = 4.0, 3.0, 6.0, 10.0, 0.25
local X = coop8_items_edrops or {}
coop8_items_edrops = X
X.held, X.host, X.chosen, X.allow = X.held or {}, X.host or {}, X.chosen or {}, X.allow or {}
function coop8_items_edrop_hold(friend_here, host, allowed)
    return friend_here == true and host ~= true and allowed ~= true
end
function coop8_items_edrop_step(h, list, now)
    for i, d in ipairs(list) do
        if not d.used and (d.x - h.x) ^ 2 + (d.y - h.y) ^ 2 + (d.z - h.z) ^ 2 <= EDROP_R * EDROP_R and math.abs(d.t - h.t) <= EDROP_PAIR then
            return "host", i
        end
    end
    if now - h.t >= EDROP_WAIT then return "own" end
    return "wait"
end
local function edrop_host() return coop8_enemies_is_host == nil or coop8_enemies_is_host() == true end
-- (for the host anybody; a guest waits for the host's word alone)
local function friend_here(now) return coop8_friend_pos ~= nil and (coop8_friend_pos(now) ~= nil or (edrop_host() and any_here(now))) end
-- (in the game's ChooseEnemyDrop, through the hook below) true: our pick is held, the call skipped
function coop8_items_edrop_pre(args)
    X.last = nil
    if coop8_items_gen ~= GEN then return false end
    local req = sdk.to_managed_object(args[3])
    local p = req and req:get_field("ItemSpawnPosition")
    if not p then return false end
    local now = os.clock()
    X.last = { x = p.x, y = p.y, z = p.z, t = now }
    local allowed = false
    for i = #X.allow, 1, -1 do
        local a = X.allow[i]
        if now - a.t > 3 then table.remove(X.allow, i)
        elseif (a.x - p.x) ^ 2 + (a.z - p.z) ^ 2 < 0.5 then allowed = true table.remove(X.allow, i) end
    end
    if not coop8_items_edrop_hold(friend_here(now), edrop_host(), allowed) then return false end
    X.held[#X.held + 1] = { x = p.x, y = p.y, z = p.z, t = now, q = req:get_field("ItemSpawnRotation"), tbl = req:get_field("DropTableName") }
    X.last = nil
    return true
end
function coop8_items_edrop_post()
    if coop8_items_gen ~= GEN or not X.last then return end
    if edrop_host() and friend_here(X.last.t) then X.chosen[#X.chosen + 1] = X.last end
    X.last = nil
end
if not coop8_edrop_hooked then
    local td = sdk.find_type_definition("app.ItemSpawnInfoHolder")
    local mt = nil
    for _, m in ipairs(td and td:get_methods() or {}) do if m:get_name() == "ChooseEnemyDrop" then mt = m end end
    if mt then
        coop8_edrop_hooked = true
        local skipped = false
        sdk.hook(mt, function(args)
            skipped = false
            local f = coop8_items_edrop_pre
            if f then
                local ok, r = pcall(f, args)
                if ok and r == true then skipped = true return sdk.PreHookResult.SKIP_ORIGINAL end
            end
        end, function(r)
            if skipped then skipped = false return sdk.to_ptr(0) end          -- (nothing picked: nothing comes out)
            local f = coop8_items_edrop_post
            if f then pcall(f) end
            return r
        end)
    end
end
local roll_m = nil
local function roll_own(h)
    local holder = (find_all("app.ItemSpawnInfoHolder") or {})[1]
    if not holder or not h.tbl then return false end
    if not roll_m then
        for _, m in ipairs(holder:get_type_definition():get_methods()) do
            local ps = m:get_param_types()
            if m:get_name() == "RequestEnemyDrop" and #ps == 7 and ps[1]:get_name() == "String" then roll_m = m end
        end
    end
    if not roll_m then return false end
    X.allow[#X.allow + 1] = { x = h.x, z = h.z, t = os.clock() }
    local at = Vector3f.new(h.x, h.y, h.z)
    local q = h.q or Quaternion.new(1, 0, 0, 0)
    local ok, r = pcall(roll_m.call, roll_m, holder, h.tbl, at, q, at, q, false, 0.0)
    return ok and r ~= nil
end
-- every pickup lying in the world, by object and place (a pooled pickup comes out again elsewhere)
local function all_pickups()
    local out = {}
    for _, c in ipairs(find_all("app.InteractItemGet") or {}) do
        local go = safe(c.call, c, "get_GameObject")
        local p = go and safe(function() return go:call("get_Transform"):call("get_Position") end)
        if p then
            local key = string.format("%s@%.1f,%.1f,%.1f", tostring(safe(go.get_address, go)), p.x, p.y, p.z)
            out[key] = { c = c, p = p }
        end
    end
    return out
end
local function pickup_item(c)
    local core = safe(c.get_field, c, "ItemCore")
    local w = core and (safe(core.get_field, core, "<work>k__BackingField") or safe(core.call, core, "get_work"))
    return w and safe(w.get_field, w, "ItemID"), w and safe(w.get_field, w, "StackSize")
end
local edrop_t = 0
local function edrop_steps(now)
    if now - edrop_t < EDROP_LOOK then return end
    edrop_t = now
    -- the host's: a pickup new since the last look, near an enemy's pick
    for i = #X.chosen, 1, -1 do if now - X.chosen[i].t > 5 then table.remove(X.chosen, i) end end
    if #X.chosen > 0 or X.seen or (friend_here(now) and edrop_host()) then
        local cur = all_pickups()
        if X.seen then
            for key, it in pairs(cur) do
                if not X.seen[key] then
                    for i, c in ipairs(X.chosen) do
                        if (it.p.x - c.x) ^ 2 + (it.p.z - c.z) ^ 2 < 2.25 and math.abs(it.p.y - c.y) < 2 then
                            local id, n = pickup_item(it.c)
                            if id and n and n > 0 and coop8_send_event then
                                coop8_send_event(string.format("edrop %d %d %.2f %.2f %.2f", id, n, c.x, c.y, c.z))
                                log(string.format("enemy's drop here: %s x%d at %.1f %.1f %.1f, told the friend", coop8_items_item_name(id), n, c.x, c.y, c.z))
                            end
                            table.remove(X.chosen, i)
                            break
                        end
                    end
                end
            end
        end
        X.seen = (#X.chosen > 0 or (friend_here(now) and edrop_host())) and cur or nil      -- (only the host looks)
    end
    -- a guest's: our held picks
    for i = #X.host, 1, -1 do if now - X.host[i].t > EDROP_KEEP then table.remove(X.host, i) end end
    for i = #X.held, 1, -1 do
        local h = X.held[i]
        local act, k = coop8_items_edrop_step(h, X.host, now)
        if act == "host" then
            local d = X.host[k]
            d.used = true
            table.remove(X.held, i)
            local name = coop8_items_item_name(d.id)
            if coop8_items_pool_free(d.id) > 0 and put_on_ground({ id = d.id, n = d.n, x = h.x, y = h.y, z = h.z }, h.q) then
                log(string.format("enemy's drop: the host's %s x%d, here too at %.1f %.1f %.1f", name, d.n, h.x, h.y, h.z))
            else
                log(string.format("enemy's drop: the host's %s x%d isn't in our area's drop pool: our own roll, ok=%s", name, d.n, tostring(roll_own(h))))
            end
        elseif act == "own" then
            table.remove(X.held, i)
            log(string.format("enemy's drop: no word from the host in %.0f s: our own roll at %.1f %.1f %.1f, ok=%s", EDROP_WAIT, h.x, h.y, h.z, tostring(roll_own(h))))
        end
    end
end
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_items_gen ~= GEN then return end
    local id, n, x, y, z = text:match("^edrop (%d+) (%d+) (%S+) (%S+) (%S+)$")
    if not id then return end
    x, y, z = tonumber(x), tonumber(y), tonumber(z)
    if not (x and y and z) then return end
    X.host[#X.host + 1] = { id = math.tointeger(tonumber(id)), n = math.tointeger(tonumber(n)), x = x, y = y, z = z, t = os.clock() }
end
re.on_frame(function()
    if coop8_items_gen ~= GEN then return end
    local ok, err = pcall(edrop_steps, os.clock())
    if not ok and os.clock() - (X.err_t or -100) > 10 then X.err_t = os.clock() log("enemy drop error: " .. tostring(err)) end
end)

log("loaded (generation " .. GEN .. ")")
