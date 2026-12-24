-- t_pick_examine.lua (dev test, ~6 s, result in TPX2.result): the friend's pick-up waits while our player examines an
-- item. Playtest 2026-12-05: both players opened the truck key's drawer; the owner was in the key's close-up examine
-- (GUIManager DetailSearch flow) when the friend's "ipick" came: the mod took the key out of the owner's world under the
-- examine and put the friend's key items in the owner's bag, and the owner's game hung in the examine for good.
-- Here: our player "examines" (coop8_items_test_examining) while the friend's pick-up of a supply lying out here comes,
-- with a key-item re-sync for one we held before: while examining (and EXAMINE grace after) the supply stays out and
-- the re-sync waits in the queue; once the examine is over both go through.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local I = coop8_items
if not I then return "FAIL coop8_items missing" end
-- the rule: busy while examining and a grace after (E: its record)
local bad = {}
local E = {}
local function busy(now, ex) local ok, r = pcall(coop8_items_examine_busy, E, now, ex) if not ok then bad[#bad + 1] = tostring(r) end return r end
if not coop8_items_examine_busy then bad[#bad + 1] = "coop8_items_examine_busy missing"
else
    if busy(0, false) ~= false then bad[#bad + 1] = "busy before any examine" end
    if busy(1, true) ~= true then bad[#bad + 1] = "not busy while examining" end
    if busy(2, true) ~= true then bad[#bad + 1] = "not busy while examining (2)" end
    if busy(2.5, false) ~= true then bad[#bad + 1] = "not busy just after the examine" end
    if busy(3.9, false) ~= true then bad[#bad + 1] = "not busy 1.9 s after the examine" end
    if busy(4.1, false) ~= false then bad[#bad + 1] = "still busy 2.1 s after the examine" end
end
local RULE = #bad > 0 and ("the rule: " .. table.concat(bad, "; ") .. "; ") or ""
-- live: a supply lying out here (not Lei / a treasure), and a key item we held before
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local arr = scene:call("findComponents(System.Type)", sdk.typeof("app.Spawn.ItemSpawnInfo"))
local S, SC, SITEM
for _, c in ipairs(arr:get_elements()) do
    local go = safe(c.call, c, "get_GameObject")
    local f = go and safe(go.call, go, "get_Folder")
    local id = go and f and (safe(f.call, f, "get_Name") .. "/" .. safe(go.call, go, "get_Name")):gsub("%s", "_")
    local item = safe(c.call, c, "get_spawnItemId") or 0
    -- (a material or a herb: the kill shows on it; a tombstone plate stayed "out" after it)
    if (not S or not S:find("_Material_")) and id and id:find("_ItemSet_ResourceItem") and not id:find("_EmDrop_")
        and safe(c.call, c, "get_isSpawned") == true and safe(c.call, c, "get_isCompleted") ~= true and not I.done[id]
        and item ~= 0 and not coop8_items_each_own(item) then
        S, SC, SITEM = id, c, item
    end
end
if not S then return "SKIP no supply lying out here" end
local im = sdk.get_managed_singleton("app.InventoryManager")
local h = safe(im.call, im, "get_histories")
local HELD = 2328275556                       -- (the truck key bundle: bot B held it once; an "ever" re-sync adds nothing)
if not (h and safe(h.call, h, "Contains", HELD) == true) then return "SKIP this game never held " .. HELD end
local SHARE = coop8_share_supplies          -- (each player's own since 2026-12-23: shared for this test)
coop8_share_supplies = true
local function dispatch(text) for _, hd in ipairs(coop8_event_handlers or {}) do pcall(hd, text) end end
local function queued()
    for _, q in ipairs(I.inv_queue or {}) do if q.item == HELD and q.why == "re-sync" then return true end end
    return false
end
-- out here: still lying in our world, and the mod hasn't taken it out (I.done: its decision, made before requestKill)
local function out_here() return not I.done[S] and safe(SC.call, SC, "get_isSpawned") == true and safe(SC.call, SC, "get_isCompleted") ~= true end
local TOKEN = {}                     -- (an earlier run's on_frame stays registered: it must leave this run alone)
TPX2 = { result = nil, t0 = os.clock(), stage = 1, token = TOKEN }
coop8_items_test_examining = true
dispatch(string.format("ipick %s %d 1", S, SITEM))
dispatch(string.format("ikey = %d 1", HELD))
local function finish(r)
    coop8_items_test_examining = nil
    coop8_share_supplies = SHARE
    if RULE ~= "" then r = "FAIL " .. RULE .. "live: " .. r end
    TPX2.result = r
end
re.on_frame(function()
    if not TPX2 or TPX2.token ~= TOKEN or TPX2.result then return end
    local dt = os.clock() - TPX2.t0
    if TPX2.stage == 1 and dt >= 1.0 then
        if not out_here() then return finish("FAIL " .. S .. " taken out of our world while our player examined an item") end
        if not I.pending[S] then return finish("FAIL the friend's pick-up of " .. S .. " isn't waiting while we examine") end
        if not queued() then return finish("FAIL the key-item re-sync went through while we examined an item") end
        coop8_items_test_examining = false          -- the examine is over
        TPX2.stage, TPX2.t1 = 2, os.clock()
    elseif TPX2.stage == 2 and os.clock() - TPX2.t1 >= 1.2 then
        if not out_here() then return finish("FAIL " .. S .. " taken out 1.2 s after the examine (the grace is 2 s)") end
        TPX2.stage = 3
    elseif TPX2.stage == 3 and os.clock() - TPX2.t1 >= 4.5 then
        local r = {}
        if not I.done[S] then r[#r + 1] = S .. " not taken out 4.5 s after the examine" end
        if I.pending[S] then r[#r + 1] = "the pick-up still waiting" end
        if queued() then r[#r + 1] = "the re-sync still queued" end
        finish(#r == 0 and ("PASS " .. S .. " stayed out while we examined, taken out 2-4.5 s after (gone from the world: "
            .. tostring(not out_here()) .. "); the re-sync waited too")
            or ("FAIL " .. table.concat(r, "; ")))
    end
end)
return "running (" .. S .. ")"
