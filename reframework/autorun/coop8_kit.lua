-- coop8_kit.lua: village-coop, your own Lei, weapons and weapon upgrades, kept by the mod across worlds and loads.
-- Owner 2026-11-30: "make the players lei balance not shared so the individual can choose what they want to upgrade
-- and those upgrades and lei balance stay no matter if the player jumps back to their world or to other players
-- world"; asked: the weapons you own follow you too, and a New Game starts fresh.
-- Each game keeps its own Lei and upgrades anyway (the merchant isn't shared; Lei and treasures lying around are each
-- your own: coop8_items.lua). What this adds: a record of ours (reframework/data/coop8_kit.txt, per inventory - Ethan's,
-- Chris's in his chapter... by InventoryManager.getActiveInventoryName): our Lei and, per weapon we own (its item id),
-- the Duke's upgrade levels (InstanceWork.CustomParameterWorks: power, rate of fire, reload, capacity), its attachments
-- (CustomPartsWorks: item id, active) and its "fully upgraded" flags. In play it follows the inventory (read every
-- READ_EVERY s, written when it changes). After a load we chose (Continue / Load Game: SceneTransitionManager
-- requestLoadGameJump - joining a friend's chapter, going back to our own save, an older save) it is put back once we
-- are in play: Lei set, every recorded weapon we don't have added, and every recorded weapon's upgrades and
-- attachments set and applied by the game; only then does it follow the inventory again, so a load never writes the
-- save's older values over it. Any other load (the game's own retry after a death, a chapter change) keeps the game's
-- values, as in the game: the Lei picked up since comes back to the world, so putting it back would double it. A New
-- Game (requestNewGameJump, either campaign) starts a record of its own: its Lei and weapons are recorded from there.
-- Each playthrough of ours has its own record (2026-12-27; there was one for all of them: a New Game, then an older
-- playthrough's save loaded, and that save got the new game's Lei and weapons). See "Our playthroughs" below.
-- RE8 facts, bot B 2026-11-30: app.Inventory getMoney / setMoney (MaxMoney 9999999); a weapon's InstanceWork
-- CustomParameterWorks = List of 4 CustomParameterWork { CustomizedLevel }, CustomPartsWorks = List of CustomPartsWork
-- { ItemID, IsActive } (reference types); WeaponGunCore.makeCustomParameter() and
-- InventoryManager.applyCustomizeParameter() make the game use them. A weapon is added with
-- InventoryManager.createItemCore(id, 1, 0, 0) and Inventory.addItem(work, false, false, false): createAndAddItem, fine
-- for ammo, returned nothing for a GM 79 (bot A, 2026-11-30).
-- A co-op save (coop8_coopsave.lua, 2026-12-16) has a record of its own, coop8_kit_slot<n>.txt, which works the same way:
-- what we earn in the host's world stays there. In the host's world before the first save there, nothing is recorded.
-- SAFETY: nothing during a load or a scene change; everything in pcall; the inventory is looked up again every time.

local GEN = (coop8_kit_gen or 0) + 1
coop8_kit_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_kit] " .. tostring(msg)) end end

local FILE = "coop8_kit.txt"
local READ_EVERY = 2.0      -- s between looks at the inventory in play
local SETTLE = 2.0          -- s in play after a load before the record is put back
local WEAPONS = { WeaponGunCore = true, WeaponMeleeCore = true }

local OLD = coop8_kit
coop8_kit = { rec = OLD and OLD.rec or nil, player = nil, wanted = OLD and OLD.wanted or false, reset = OLD and OLD.reset or false,
    applied = false, settle_t = nil, read_t = 0, puts = OLD and OLD.puts or 0, passes = 0, tries = {} }
local K = coop8_kit
K.src = OLD and OLD.src or nil             -- whose record K.rec is: "own" or a co-op save's slot

-- The record: { [inventory name] = { money = n, weapons = { [item id] = { levels = { n... }, parts = { { id, active }... },
-- perf = bool, att = bool } } } }, as text:
--   inv <name> money <n>
--   w <name> <item id> <level,level,...|-> <part:1,part:0,...|-> <perf 0/1> <att 0/1>
local function serialize(rec)
    local out = { "kit 1" }
    local names = {}
    for n in pairs(rec or {}) do names[#names + 1] = n end
    table.sort(names)
    for _, n in ipairs(names) do
        local sec = rec[n]
        out[#out + 1] = string.format("inv %d money %d", n, sec.money or 0)
        local ids = {}
        for id in pairs(sec.weapons or {}) do ids[#ids + 1] = id end
        table.sort(ids)
        for _, id in ipairs(ids) do
            local w = sec.weapons[id]
            local lv, pa = {}, {}
            for _, v in ipairs(w.levels or {}) do lv[#lv + 1] = tostring(v) end
            for _, p in ipairs(w.parts or {}) do pa[#pa + 1] = string.format("%d:%d", p[1], p[2] and 1 or 0) end
            out[#out + 1] = string.format("w %d %d %s %s %d %d", n, id, #lv > 0 and table.concat(lv, ",") or "-",
                #pa > 0 and table.concat(pa, ",") or "-", w.perf and 1 or 0, w.att and 1 or 0)
        end
    end
    return table.concat(out, "\n") .. "\n"
end
local function parse(text)
    if type(text) ~= "string" or not text:find("^kit 1") then return nil end
    local rec = {}
    for line in text:gmatch("[^\n]+") do
        local n, money = line:match("^inv (%-?%d+) money (%-?%d+)$")
        if n then rec[tonumber(n)] = { money = tonumber(money), weapons = {} } end
        local wn, id, lv, pa, perf, att = line:match("^w (%-?%d+) (%d+) (%S+) (%S+) (%d) (%d)$")
        if wn and rec[tonumber(wn)] then
            local w = { levels = {}, parts = {}, perf = perf == "1", att = att == "1" }
            for v in lv:gmatch("%-?%d+") do w.levels[#w.levels + 1] = tonumber(v) end
            for pid, act in pa:gmatch("(%d+):(%d)") do w.parts[#w.parts + 1] = { tonumber(pid), act == "1" } end
            rec[tonumber(wn)].weapons[tonumber(id)] = w
        end
    end
    return rec
end
-- (src: "own" our first playthrough, "run<n>" another of ours, a number: a co-op save's slot)
local function file_of(src)
    if src == "own" then return FILE end
    return "coop8_kit_" .. (type(src) == "number" and "slot" or "") .. src .. ".txt"
end
local function save_rec()
    local f = file_of(K.src)
    local ok = pcall(fs.write, f, serialize(K.rec))
    if not ok then log("couldn't write " .. f) end
end
-- A record that is there but can't be read (held by a virus scanner, a backup) isn't an empty one: taken as empty, the
-- next look wrote over it (review 2026-12-21). false then: the record isn't kept until it could be read.
function coop8_kit_read(src, read, exists)
    if src == "none" then return {} end
    local f = file_of(src)
    local text = read(f)
    if (text == nil or text == "") and exists(f) then return nil end
    return parse(text) or {}
end
local function on_disk(f)
    for _, p in ipairs(safe(fs.glob, [[coop8_kit.*\.txt]]) or {}) do if p:sub(-#f) == f then return true end end
    return false
end
local function read_rec(src)
    local rec = coop8_kit_read(src, function(f) return safe(fs.read, f) end, on_disk)
    if not rec then
        if not K.unread then K.unread = true log(file_of(src) .. " can't be read right now: asked again") end
        return false
    end
    K.src, K.rec, K.unread = src, rec, nil
    return true
end

-- Our playthroughs -----------------------------------------------------------------------------------------------------
-- The game doesn't say which playthrough a save is of, so we note it: a New Game gets a number of its own, and each save
-- slot we see written (coop8_coopsave_may_write) goes on a list with its time stamp and that number (RUNS_FILE). A load
-- (coop8_kit_on_slot, from coop8_hostworld.lua, just before the game applies it) looks its slot up there. A slot that isn't
-- on the list with that very stamp (saved before this version, on another PC or with the mod off) is a playthrough we don't
-- know: nothing is put over it, and a new record follows it from there. K.run: the one we're in; its text: "runs 1",
-- "now <n>", then "slot <n> stamp <i> run <n>".
local RUNS_FILE = "coop8_kit_runs.txt"
local WRITE_FOR = 30.0      -- s a write may take to show in the game's table
local function save_runs()
    local out, slots = { "runs 1", "now " .. K.run }, {}
    for n in pairs(K.runs) do slots[#slots + 1] = n end
    table.sort(slots)
    for _, n in ipairs(slots) do out[#out + 1] = string.format("slot %d stamp %d run %d", n, K.runs[n].stamp, K.runs[n].run) end
    if not pcall(fs.write, RUNS_FILE, table.concat(out, "\n") .. "\n") then log("couldn't write " .. RUNS_FILE) end
end
K.run, K.runs, K.writes = OLD and OLD.run, OLD and OLD.runs, OLD and OLD.writes or {}
if not K.run or not K.runs then
    local text = safe(fs.read, RUNS_FILE) or ""
    K.run, K.runs = math.tointeger(tonumber(text:match("\nnow (%d+)"))) or 0, {}
    for n, stamp, run in text:gmatch("\nslot (%d+) stamp (%-?%d+) run (%d+)") do
        K.runs[math.tointeger(tonumber(n))] = { stamp = math.tointeger(tonumber(stamp)), run = math.tointeger(tonumber(run)) }
    end
end
local function own_src() return K.run == 0 and "own" or "run" .. K.run end
function coop8_kit_own_file() return file_of(own_src()) end        -- (for the tests)
-- another playthrough begins: the first number no save has, its record empty
local function new_run()
    local used, n = {}, 0
    for _, e in pairs(K.runs) do used[e.run] = true end
    for _, w in pairs(K.writes) do used[w.run] = true end
    while used[n] do n = n + 1 end
    K.run, K.reset, K.wanted = n, true, false
    pcall(fs.write, file_of(own_src()), serialize({}))
end
-- our own game is about to be written to that slot (before: its time stamp now)
function coop8_kit_on_own_write(slot, before)
    if coop8_kit_gen ~= GEN or math.type(slot) ~= "integer" or slot < 0 or slot > 20 then return end      -- (above: Shadows of Rose)
    K.writes[slot] = { before = before, run = K.run, t = os.clock() }
end
-- the writes that have shown since: on the list
local function settle_writes(now)
    if next(K.writes) == nil then return end
    local stamps, changed = coop8_coopsave_stamps and coop8_coopsave_stamps(0) or nil, false
    for slot, w in pairs(K.writes) do
        local s = stamps and stamps[slot]
        if s and s ~= w.before then
            K.runs[slot], K.writes[slot], changed = { stamp = s, run = w.run }, nil, true
        elseif now - w.t > WRITE_FOR or now < w.t then K.writes[slot] = nil end
    end
    if changed then save_runs() end
end
-- a save slot is about to be applied: which playthrough of ours is it? (-1: the game picked one itself, not always the newest:
-- known only when every save of ours is of the same one)
function coop8_kit_on_slot(slot)
    if coop8_kit_gen ~= GEN then return end
    if coop8_hostworld_brings and coop8_hostworld_brings() then return end         -- (our things as they are now)
    if coop8_rose_here and coop8_rose_here() or math.type(slot) == "integer" and slot > 20 then return end
    settle_writes(os.clock())
    local coop = coop8_coopsave and coop8_coopsave.list or {}
    if slot ~= nil and coop[slot] then return end                                  -- (a co-op save: a record of its own)
    local stamps, run = coop8_coopsave_stamps and coop8_coopsave_stamps(0) or {}, nil
    local function run_of(n) local e = K.runs[n] return e and e.stamp == stamps[n] and e.run or nil end
    if slot == -1 then
        for n in pairs(stamps) do
            if not coop[n] then
                local r = run_of(n)
                if not r or run and run ~= r then run = nil break end
                run = r
            end
        end
    else run = run_of(slot) end
    if run then K.run, K.reset = run, false          -- (a New Game left before its record began: not this one's to empty)
    else
        new_run()
        if stamps[slot] then K.runs[slot] = { stamp = stamps[slot], run = K.run } end
    end
    log("slot " .. tostring(slot) .. (run and ": our playthrough " or ": a playthrough we don't know, its own Lei and weapons stay; from now on ") .. K.run)
    save_runs()
end
local writes_t = 0
re.on_frame(function()
    local now = os.clock()
    if coop8_kit_gen ~= GEN or next(K.writes) == nil or now - writes_t < 0.5 and now >= writes_t then return end
    writes_t = now
    pcall(settle_writes, now)
end)
if not K.rec or not K.src then read_rec(own_src()) end
-- whose things these are: our playthrough's ("own", "run<n>"), a co-op save's slot, nil (the host's world, not saved yet), "none" (a save in doubt: no record)
local function source()
    if coop8_coopsave_kit then
        local src = coop8_coopsave_kit()
        if src == "own" then return own_src() end
        return src
    end
    if coop8_hostworld and coop8_hostworld.borrowed then return nil end
    return own_src()
end

local function list_items(list)
    local out = {}
    for i = 0, (list and safe(list.call, list, "get_Count") or 0) - 1 do out[#out + 1] = safe(list.call, list, "get_Item", i) end
    return out
end
-- our inventory now, as a record section; nil when it can't be read (written down as no money and no weapons, it would
-- have been "put back" so at the next load; review 2026-12-21)
function coop8_kit_snapshot(inv)
    local money, items = safe(inv.call, inv, "getMoney"), safe(inv.call, inv, "get_items")
    if money == nil or items == nil or safe(items.call, items, "get_Count") == nil then return nil end
    local sec = { money = money, weapons = {} }
    for _, it in ipairs(list_items(items)) do
        local tn = safe(function() return it:get_type_definition():get_name() end)
        local w = WEAPONS[tn] and safe(it.call, it, "get_work")
        local id = w and safe(w.get_field, w, "ItemID")
        if id and id ~= 0 then
            local e = { levels = {}, parts = {}, perf = safe(w.get_field, w, "<isPerformanceFullCustom>k__BackingField") == true,
                att = safe(w.get_field, w, "<isAttachmentFullCustom>k__BackingField") == true }
            for _, c in ipairs(list_items(safe(w.get_field, w, "CustomParameterWorks"))) do e.levels[#e.levels + 1] = safe(c.get_field, c, "CustomizedLevel") or 0 end
            for _, c in ipairs(list_items(safe(w.get_field, w, "CustomPartsWorks"))) do
                e.parts[#e.parts + 1] = { safe(c.get_field, c, "ItemID") or 0, safe(c.get_field, c, "IsActive") == true }
            end
            sec.weapons[id] = e
        end
    end
    return sec
end
local function inv_name(im)
    local n = safe(im.call, im, "getActiveInventoryName")
    return n and tonumber(safe(n.get_field, n, "V") or 0) or 0
end
local function section_text(n, sec) return serialize({ [n] = sec }) end

-- The story's item boxes (probed 2026-11-30, bot B). Village has no item box a player opens: app.ItemBoxManager holds 4
-- boxes the story uses when it takes our things away (InventoryManager.moveTo(box) copies the inventory's items and Lei
-- into the box and the items leave the bag a moment later; moveFrom(box) gives them back), one per inventory
-- (app.InventoryItemBoxMap.CorrespondingItemBox, inventory name hash -> box name hash: Ethan's -> Box0, Chapter2_1 ->
-- Box1, Chapter2_3 -> Box2, Chapter3_2 -> Box3). Each game does that with its own story, so there is nothing to share;
-- but while our weapons sit in the box the inventory has none, and following it would write a record without them, and
-- a load we chose that lands there would put them back into a bag the story emptied (then the story's own moveFrom
-- would give them twice). So while the story keeps our gear (every recorded weapon gone from the bag, one of them in our
-- inventory's box) the record is neither followed nor put back; that waits until the story has given it back.
-- (Calling moveFrom from a script crashed bot B: the mod never does.)
local function stored_away(rec_weapons, have, box)
    local any_rec, any_box = false, false
    for id in pairs(rec_weapons or {}) do
        any_rec = true
        if have[id] then return false end
        if box[id] then any_box = true end
    end
    return any_rec and any_box
end
local function our_box(im)
    local n = safe(im.call, im, "getActiveInventoryName")
    local h = n and safe(n.get_field, n, "H")
    if not h then return nil end
    local td = sdk.find_type_definition("app.InventoryItemBoxMap")         -- (looked up each time: nothing cached)
    local f = td and td:get_field("CorrespondingItemBox")
    local box_map = f and safe(f.get_data, f, nil)
    if not box_map then return nil end
    if safe(box_map.call, box_map, "ContainsKey", h) ~= true then return nil end
    local bh = safe(box_map.call, box_map, "get_Item", h)
    local bm = sdk.get_managed_singleton("app.ItemBoxManager")
    return bh and bm and safe(bm.call, bm, "findItemBox(System.UInt32)", bh) or nil
end
local function ids_in(list, weapons_only)
    local out = {}
    for _, it in ipairs(list_items(list)) do
        local ok = not weapons_only or WEAPONS[safe(function() return it:get_type_definition():get_name() end)]
        local w = ok and safe(it.call, it, "get_work")
        local id = w and safe(w.get_field, w, "ItemID")
        if id and id ~= 0 then out[id] = true end
    end
    return out
end
-- how many entries our inventory's box holds now (coop8_items.lua: a key item gone counts as put away only while the
-- box has just filled up; a box the story leaves full after giving things back says nothing later, review 2026-11-30)
function coop8_story_box_count()
    local im = sdk.get_managed_singleton("app.InventoryManager")
    local box = im and our_box(im)
    local items = box and safe(box.call, box, "get_items")
    return items and safe(items.call, items, "get_Count") or 0
end
-- the item ids in our inventory's box now (coop8_items.lua: a key item the story put there isn't "used up")
function coop8_story_box_ids()
    local im = sdk.get_managed_singleton("app.InventoryManager")
    local box = im and our_box(im)
    local items = box and safe(box.call, box, "get_items")
    if not items or (safe(items.call, items, "get_Count") or 0) == 0 then return {} end
    return ids_in(items, false)
end
-- true while the story keeps the recorded weapons of this inventory in its box
local function gear_stored(im, inv, sec)
    if coop8_kit_test_box then return stored_away(sec and sec.weapons, ids_in(safe(inv.call, inv, "get_items"), true), coop8_kit_test_box) end
    if not (sec and next(sec.weapons or {})) then return false end
    local box = our_box(im)
    local items = box and safe(box.call, box, "get_items")
    if not items or (safe(items.call, items, "get_Count") or 0) == 0 then return false end
    return stored_away(sec.weapons, ids_in(safe(inv.call, inv, "get_items"), true), ids_in(items, false))
end

-- put a recorded section back: Lei; weapons we don't have added (true: some were added, their upgrades on the next
-- pass, once they are in the inventory); upgrades and attachments set on the ones we have
local function put_back(im, inv, sec)
    local added = false
    if sec.money and safe(inv.call, inv, "getMoney") ~= sec.money then safe(inv.call, inv, "setMoney", sec.money) end
    local have = {}
    for _, it in ipairs(list_items(safe(inv.call, inv, "get_items"))) do
        local tn = safe(function() return it:get_type_definition():get_name() end)
        local w = WEAPONS[tn] and safe(it.call, it, "get_work")
        local id = w and safe(w.get_field, w, "ItemID")
        if id then have[id] = { it = it, w = w } end
    end
    local changed = false
    for id, rw in pairs(sec.weapons or {}) do
        local h = have[id]
        if not h then
            K.tries[id] = (K.tries[id] or 0) + 1
            if K.tries[id] <= 2 then
                local core = safe(im.call, im, "createItemCore", id, 1, 0, 0)
                local w = core and safe(core.call, core, "get_work")
                if w and pcall(inv.call, inv, "addItem", w, false, false, false) then
                    added = true
                    log("weapon " .. id .. " put back in our inventory")
                end
            elseif K.tries[id] == 3 then
                log("weapon " .. id .. " couldn't be put back in our inventory")
            end
        else
            local works = list_items(safe(h.w.get_field, h.w, "CustomParameterWorks"))
            for i, c in ipairs(works) do
                local want = rw.levels[i]
                if want and safe(c.get_field, c, "CustomizedLevel") ~= want then pcall(c.set_field, c, "CustomizedLevel", want) changed = true end
            end
            local plist = safe(h.w.get_field, h.w, "CustomPartsWorks")
            local now_parts = list_items(plist)
            local same = #now_parts == #rw.parts
            for i, c in ipairs(now_parts) do
                local p = rw.parts[i]
                if not p or safe(c.get_field, c, "ItemID") ~= p[1] or (safe(c.get_field, c, "IsActive") == true) ~= p[2] then same = false end
            end
            if plist and not same then
                pcall(plist.call, plist, "Clear")
                for _, p in ipairs(rw.parts) do
                    local c = sdk.create_instance("app.ItemCore.InstanceWork.CustomPartsWork")
                    if c then
                        c = c:add_ref()
                        pcall(c.set_field, c, "ItemID", p[1])
                        pcall(c.set_field, c, "IsActive", p[2])
                        pcall(plist.call, plist, "Add", c)
                    end
                end
                changed = true
            end
            pcall(h.w.set_field, h.w, "<isPerformanceFullCustom>k__BackingField", rw.perf == true)
            pcall(h.w.set_field, h.w, "<isAttachmentFullCustom>k__BackingField", rw.att == true)
            if changed then pcall(h.it.call, h.it, "makeCustomParameter") end
        end
    end
    if changed then pcall(im.call, im, "applyCustomizeParameter") end
    return added
end

-- the loads we chose and a New Game, from the game's own scene changes. A Restart (the pause menu's "Restart from
-- previous save?" Yes, GUIPauseMenu.onRestartDecide; the game over screen's, GUIGameOver.onRestart; the DLC's the same)
-- is the game's own retry: the load it starts within RETRY_FOR s keeps the game's values, whichever call it goes
-- through (2026-11-30: a retry's path couldn't be driven in a bot; this holds either way). The mark goes with the
-- Restart's own scene change (a new player object), so a load we choose after it is put back as usual (review
-- 2026-11-30: a retry that doesn't go through requestLoadGameJump left the mark up for 30 s).
local RETRY_FOR = 30.0
coop8_kit_on_jump = function(kind)
    if coop8_kit_gen ~= GEN then return end
    if kind == "retry" then K.retry_t = os.clock() log("a Restart: the game's own values are kept") return end
    if coop8_mercs_here and coop8_mercs_here() then return end     -- (The Mercenaries: its own money and weapons, each run anew)
    if coop8_rose_here and coop8_rose_here() then return end       -- (Shadows of Rose, 2026-12-22: no Lei, a bag of its own - not this record's)
    if kind == "new" and not (coop8_own_new_game and coop8_own_new_game()) then return end        -- (the story goes on: coop8_ghost.lua)
    if kind == "new" then
        new_run()
        K.retry_t = nil
        save_runs()
        log("a New Game: our playthrough " .. K.run .. ", its record starts fresh")
        return
    end
    if K.retry_t and os.clock() - K.retry_t < RETRY_FOR and os.clock() >= K.retry_t then
        K.retry_t = nil
        log("the Restart's load: the record follows the game's values")
        return
    end
    if coop8_hostworld_brings and coop8_hostworld_brings() then
        K.wanted = false
        log("the host's world: our things come along as they are")
        return
    end
    K.wanted = true
    log("a load we chose: the record is put back once we're in play")
end
if not coop8_kit_hooked then
    coop8_kit_hooked = true
    for _, mt in ipairs(sdk.find_type_definition("app.SceneTransitionManager"):get_methods()) do
        local n = mt:get_name()
        if n == "requestLoadGameJump" or n == "requestLoadGameJumpCh10" or n == "requestNewGameJump" or n == "requestNewGameJumpCh10" then
            sdk.hook(mt, function(args)
                local h = coop8_kit_on_jump
                if h then pcall(h, n:find("NewGame") and "new" or "load") end
            end, function(r) return r end)
        end
    end
end
if not coop8_kit_hooked_retry then
    coop8_kit_hooked_retry = true
    for _, r in ipairs({ { "app.GUIPauseMenu", "onRestartDecide" }, { "app.GUIGameOver", "onRestart" },
                         { "app.GUICh10PauseMenu", "onRestartDecide" }, { "app.GUICh10GameOver", "onRestart" } }) do
        local td = sdk.find_type_definition(r[1])
        local mt = td and td:get_method(r[2])
        if mt then
            sdk.hook(mt, function(args)                     -- (void methods; only noted, never skipped)
                local h = coop8_kit_on_jump
                if h then pcall(h, "retry") end
            end, function(ret) return ret end)
        end
    end
end

-- a new player object (a load, a Restart's scene change): settle before anything; a Restart's mark is spent
function coop8_kit_on_new_player(addr, now)
    if coop8_kit_gen ~= GEN then return end
    K.player, K.applied, K.settle_t, K.retry_t = addr, false, now + SETTLE, nil
end
-- the first save of this co-op world in that slot: its record starts from the bag as it is
function coop8_kit_on_coop_save(slot)
    if coop8_kit_gen ~= GEN or K.src == slot then return end
    K.src, K.rec, K.read_t = slot, {}, 0
    log("slot " .. slot .. " has a record of its own from here on")
end
local function steady()
    if coop8_in_play and not coop8_in_play() then return false end
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    return not (stm and safe(stm.call, stm, "get_isRunningTransition") == true)
end
local function step(now)
    if not steady() or coop8_rose_here and coop8_rose_here() or coop8_mercs_here and coop8_mercs_here() then return end
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local player = pm and safe(pm.get_field, pm, "<Player>k__BackingField")
    if not player or (coop8_menu_player and coop8_menu_player(player)) then return end
    local addr = safe(player.get_address, player)
    if addr ~= K.player then coop8_kit_on_new_player(addr, now) end      -- a load: settle first
    local im = sdk.get_managed_singleton("app.InventoryManager")
    local inv = im and safe(im.call, im, "get_activeInventory")
    if not inv then return end
    local n = inv_name(im)
    local src = source()
    if not K.applied then
        if now < K.settle_t then return end
        if (K.src ~= (src or own_src()) or not K.rec) and not read_rec(src or own_src()) then K.settle_t = now + 1.0 return end
        if K.reset then K.rec, K.reset = type(K.src) == "number" and K.rec or {}, false end      -- (never a co-op save's)
        local sec = K.rec[n]
        if K.wanted and sec then
            K.away = gear_stored(im, inv, sec)
            if K.away then K.settle_t = now + 1.0 return end        -- the story keeps our gear: once it gives it back
            K.passes = (K.passes or 0) + 1
            if put_back(im, inv, sec) and K.passes < 3 then K.settle_t = now + 0.5 return end   -- weapons added: their upgrades next
            K.puts = K.puts + 1
            log(string.format("record put back (inventory %d): %d Lei", n, sec.money or 0))
        end
        K.wanted, K.applied, K.passes, K.tries = false, true, 0, {}
        K.read_t = 0
    end
    if coop8_kit_test_hold then return end          -- (bot tests: the record left as the test set it)
    -- in the host's world (coop8_hostworld.lua) without a co-op save the record stays our own save's: what we earn or spend
    -- there stays there. And while another save is being loaded the bag is still the old one's: its things aren't for that record.
    if src == nil or src == "none" or src ~= K.src or K.reset then return end
    if now - K.read_t < READ_EVERY then return end
    K.read_t = now
    K.away = gear_stored(im, inv, K.rec[n])
    if K.away then return end                                       -- the record kept as it was before the story took it
    local snap = coop8_kit_snapshot(inv)
    if not snap then return end
    if not K.rec[n] or section_text(n, K.rec[n]) ~= section_text(n, snap) then
        K.rec[n] = snap
        save_rec()
    end
end
-- (in the inventory's own update: a weapon put in the bag anywhere else can crash the game, see coop8_items.lua)
coop8_bag_jobs = coop8_bag_jobs or {}
coop8_bag_jobs.kit = function()
    if coop8_kit_gen ~= GEN then return end
    local ok, err = pcall(step, os.clock())
    if not ok and not K.err then K.err = true log("error: " .. tostring(err)) end
end
-- for the tests
function coop8_kit_state()
    local im = sdk.get_managed_singleton("app.InventoryManager")
    return { rec = K.rec, applied = K.applied, wanted = K.wanted, reset = K.reset, puts = K.puts, inv = im and inv_name(im) or nil,
        away = K.away == true }
end
coop8_kit_on_disk = on_disk
coop8_kit_parse, coop8_kit_serialize, coop8_kit_stored_away = parse, serialize, stored_away
log("loaded (generation " .. GEN .. ")")
