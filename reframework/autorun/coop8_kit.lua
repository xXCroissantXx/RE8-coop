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
-- Game (requestNewGameJump, either campaign) wipes it: the new game's own Lei and weapons are recorded from there.
-- RE8 facts, bot B 2026-11-30: app.Inventory getMoney / setMoney (MaxMoney 9999999); a weapon's InstanceWork
-- CustomParameterWorks = List of 4 CustomParameterWork { CustomizedLevel }, CustomPartsWorks = List of CustomPartsWork
-- { ItemID, IsActive } (reference types); WeaponGunCore.makeCustomParameter() and
-- InventoryManager.applyCustomizeParameter() make the game use them. A weapon is added with
-- InventoryManager.createItemCore(id, 1, 0, 0) and Inventory.addItem(work, false, false, false): createAndAddItem, fine
-- for ammo, returned nothing for a GM 79 (bot A, 2026-11-30).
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
local function save_rec()
    local ok = pcall(fs.write, FILE, serialize(K.rec))
    if not ok then log("couldn't write " .. FILE) end
end
if not K.rec then K.rec = parse(safe(fs.read, FILE)) or {} end

local function list_items(list)
    local out = {}
    for i = 0, (list and safe(list.call, list, "get_Count") or 0) - 1 do out[#out + 1] = safe(list.call, list, "get_Item", i) end
    return out
end
-- our inventory now, as a record section
local function snapshot(inv)
    local sec = { money = safe(inv.call, inv, "getMoney") or 0, weapons = {} }
    for _, it in ipairs(list_items(safe(inv.call, inv, "get_items"))) do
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

-- the loads we chose and a New Game, from the game's own scene changes
coop8_kit_on_jump = function(kind)
    if coop8_kit_gen ~= GEN then return end
    if kind == "new" then K.reset, K.wanted = true, false log("a New Game: the record starts fresh")
    else K.wanted = true log("a load we chose: the record is put back once we're in play") end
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

local function steady()
    if coop8_in_play and not coop8_in_play() then return false end
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    return not (stm and safe(stm.call, stm, "get_isRunningTransition") == true)
end
local function step(now)
    if not steady() then return end
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local player = pm and safe(pm.get_field, pm, "<Player>k__BackingField")
    if not player or (coop8_menu_player and coop8_menu_player(player)) then return end
    local addr = safe(player.get_address, player)
    if addr ~= K.player then K.player, K.applied, K.settle_t = addr, false, now + SETTLE end      -- a load: settle first
    local im = sdk.get_managed_singleton("app.InventoryManager")
    local inv = im and safe(im.call, im, "get_activeInventory")
    if not inv then return end
    local n = inv_name(im)
    if not K.applied then
        if now < K.settle_t then return end
        if K.reset then K.rec, K.reset = {}, false end
        local sec = K.rec[n]
        if K.wanted and sec then
            K.passes = (K.passes or 0) + 1
            if put_back(im, inv, sec) and K.passes < 3 then K.settle_t = now + 0.5 return end   -- weapons added: their upgrades next
            K.puts = K.puts + 1
            log(string.format("record put back (inventory %d): %d Lei", n, sec.money or 0))
        end
        K.wanted, K.applied, K.passes, K.tries = false, true, 0, {}
        K.read_t = 0
    end
    if coop8_kit_test_hold then return end          -- (bot tests: the record left as the test set it)
    if now - K.read_t < READ_EVERY then return end
    K.read_t = now
    local snap = snapshot(inv)
    if not K.rec[n] or section_text(n, K.rec[n]) ~= section_text(n, snap) then
        K.rec[n] = snap
        save_rec()
    end
end
re.on_frame(function()
    if coop8_kit_gen ~= GEN then return end
    local ok, err = pcall(step, os.clock())
    if not ok and not K.err then K.err = true log("error: " .. tostring(err)) end
end)
-- for the tests
function coop8_kit_state()
    local im = sdk.get_managed_singleton("app.InventoryManager")
    return { rec = K.rec, applied = K.applied, wanted = K.wanted, reset = K.reset, puts = K.puts, inv = im and inv_name(im) or nil }
end
coop8_kit_parse, coop8_kit_serialize = parse, serialize
log("loaded (generation " .. GEN .. ")")
