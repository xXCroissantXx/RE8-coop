-- t_key_bundle.lua (dev test, instant; a game that has the truck key's placement loaded and never held its item, like
-- bot A on slot 1): the friend's pick-up of a key item lying in the world puts nothing in our bag by itself; what the
-- friend's bag gained comes with their key-item look ("ikey +"). Playtest 2026-12-05: the truck key placement's item,
-- 2328275556, is a bundle the game opens on pick-up: the friend's bag got 3219462766 and 13690783, and the owner's bag
-- got those AND the unopened bundle (the "ipick" put the placement's item in as it was).
local I = coop8_items
if not I then return "FAIL coop8_items missing" end
local ID, ITEM = "st10_ItemSet_KeyItem/SpawnInfo_VillageTrackKeyAndDriver_006", 2328275556
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local im = sdk.get_managed_singleton("app.InventoryManager")
local h = safe(im.call, im, "get_histories")
if h and safe(h.call, h, "Contains", ITEM) == true then return "SKIP this game held " .. ITEM .. " before" end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local arr = scene:call("findComponents(System.Type)", sdk.typeof("app.Spawn.ItemSpawnInfo"))
local here = false
for _, c in ipairs(arr:get_elements()) do
    local go = safe(c.call, c, "get_GameObject")
    local f = go and safe(go.call, go, "get_Folder")
    if go and f and (safe(f.call, f, "get_Name") .. "/" .. safe(go.call, go, "get_Name")) == ID then here = true end
end
if not here then return "SKIP the truck key's placement isn't loaded here" end
local had_pending = I.pending[ID] ~= nil
-- (slot 1 stands at the truck moment, where the game counts c21e400_01 as running: a pick-up waits for no scene here)
local real_running = coop8_event_running
coop8_event_running = function() return false end
for _, hd in ipairs(coop8_event_handlers or {}) do pcall(hd, string.format("ipick %s %d 1", ID, ITEM)) end
coop8_event_running = real_running
local queued = false
for i = #(I.inv_queue or {}), 1, -1 do
    if I.inv_queue[i].item == ITEM then queued = true table.remove(I.inv_queue, i) end      -- (never into this bot's bag)
end
if not had_pending then I.pending[ID] = nil end      -- (this bot's world keeps its truck key)
if queued then return "FAIL the friend's pick-up of the truck key put its unopened bundle " .. ITEM .. " in our bag" end
return "PASS the friend's pick-up of the truck key put nothing in our bag by itself"
