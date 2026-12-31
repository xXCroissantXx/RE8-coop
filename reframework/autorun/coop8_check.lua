-- coop8_check.lua: village-coop's world check (design: docs/superpowers/specs/2026-12-07-world-check-design.md).
-- Both games regularly compare everything the game itself saves about the world, plus the story's progress, and fix
-- what differs: the per-kind events (doors, props, pickups...) can miss things (a lost message, an unloaded area, a
-- kind nobody shares yet, a load), and this catches them.
-- RE8 facts (bots, 2026-12-07; dev/re8_coop_map):
--   * app.GlobalService.get_sSaveMarkerHolder() (static): field SaveMarkerList = every saved object loaded now
--     (SaveMarker: SaveSection -> SaveMarkerUnit: SaveComponent list); field SaveRoomDataList = the stored records
--     of objects in areas not loaded now. Read the FIELDS: from Lua the get_X getters return nil.
--   * component:call("GetSaveSection") returns that component's one live record (the same object each call).
--     Records are keyed by their own SaveGuid (not the marker's: they differ); both games use the same Guids.
--     A Guid's ToString() is garbage from Lua: the key is built from mData1..3 and mData4_0..7.
--   * app.LevelFlowManager field ProgressiveNumberList: the whole story, 73 flows, name -> node number.
--   * WriteBackSaveData on a loaded object changes its record (and a door's lock) but not the world; written into
--     a stored record, the game's own load applies it when the area loads (a door written open loaded open).
--
-- SAFETY RULE (see coop8_enemies.lua): never call anything on an object the game may have destroyed (areas unload
-- as you walk). A census entry's component is used only in the frame it was read; a fix finds its object again.

local GEN = (coop8_check_gen or 0) + 1
coop8_check_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_check] " .. tostring(msg)) end end

local CENSUS_EVERY = 5.0     -- s between censuses
local SUMMARY_EVERY = 60.0   -- s between summary log lines
local WSUM_AGAIN = 30.0      -- s: an unchanged wsum is sent again this often
-- the F9 setting (coop8_menu.lua): "fix" (default), "report" (log only, no fixes) or "off" (no census, nothing sent)
function coop8_check_mode()
    local m = coop8_world_check
    return (m == "report" or m == "off") and m or "fix"
end
local PER_FRAME = 5          -- a frame's reading: 5 stored records (~0.05 ms each) or 2 loaded ones (~0.1 ms: rebuilt
                             -- from the object), ~0.25 ms (bots 2026-12-07); each scene search (phase 3) a frame of its
                             -- own (0.4-2 ms); a census of ~860 records takes ~8 s at 30 fps, back to back

coop8_check = { census = {}, census_t = 0, walk = nil, worst_ms = 0, per_frame = PER_FRAME,
    diff = {}, where = {}, addr_key = {}, want_where = {}, sums = {}, bytes_out = 0, sent_wkeys = {}, sent_wrec = {}, my_wkeys = {},
    story_hash = 0, story_same = true, errors = 0, changed_t = {} }
local CK = coop8_check
-- Parties of up to 4 (2026-12-22): the host compares its world with every guest's, each on its own; a guest only with the
-- host's (friend 1). What the exchange keeps of a friend is swapped with them (coop8_use, coop8_ghost.lua).
if coop8_slot_fields then
    coop8_slot_fields("check", CK, { "diff", "sent_wkeys", "sent_wrec", "my_wkeys", "wsum_sent", "wsum_t", "was_linked", "role_was", "fixed",
        "summary_t", "story_same", "story_sent", "story_sent_t", "friend_story", "friend_story_t", "friend_chapter", "status" },
        function() return { diff = {}, sent_wkeys = {}, sent_wrec = {}, my_wkeys = {}, story_same = true } end)
    coop8_ev_words(coop8_ev_host, "wsum wkeys wrec wfix wskip wlater wapply wstory")
end
local function every_friend(f, ...)
    if coop8_each_friend and coop8_is_host_now and coop8_is_host_now() then return coop8_each_friend(f, ...) end
    return f(...)
end

-- ---------------------------------------------------------------- keys, states, hashes

function coop8_check_key(g)
    if not g then return nil end
    local ok, s = pcall(function()     -- mData4L holds mData4_0..7, lowest byte first: 4 reads instead of 11
        local l = g:get_field("mData4L")
        local t = { string.format("%08x%04x%04x", g:get_field("mData1"), g:get_field("mData2"), g:get_field("mData3")) }
        for i = 0, 7 do t[#t + 1] = string.format("%02x", (l >> (8 * i)) & 0xff) end
        return table.concat(t)
    end)
    return ok and s or nil
end

local SKIP_TYPES = { ["System.Guid"] = true, ["via.vec2"] = true, ["via.vec3"] = true, ["via.vec4"] = true,
    ["via.Quaternion"] = true, ["via.mat4"] = true, ["via.Position"] = true }
local SKIP_NAMES = { SectionName = true, SaveGuid = true }
-- kinds the check only reports (their owners are coop8_enemies and the story): only their top-level values count
-- (an enemy spawn record nests its AI orders 4 deep: 13 of a census's 16 ms, bot B 2026-12-07)
local SHALLOW = { ["app.Spawn.SaveDataSection_EnemySpawnInfo"] = true, ["app.GenerateZone.SaveSection_GenerateZone"] = true,
    ["app.GenerateZoneInfluenceTrigger.SaveSection_GenerateZoneInfluenceTrigger"] = true,
    ["app.SaveSection_PlayerReactionArea"] = true }
local FIELDS = {}            -- record type name -> { { name, type name } ... } in state order

local function fields_of(td)
    local tn = td:get_full_name()
    local f = FIELDS[tn]
    if f then return f end
    f = {}
    local chain, t = {}, td
    while t do
        local n = t:get_full_name()
        if n:find("^System%.") or n == "via.Object" then break end
        chain[#chain + 1] = t
        t = t:get_parent_type()
    end
    for _, ct in ipairs(chain) do                 -- the record's own fields first, base types last
        for _, fd in ipairs(ct:get_fields()) do
            if not fd:is_static() then
                local ftn = safe(function() return fd:get_type():get_full_name() end) or "?"
                local plain = ftn:find("^System%.[A-Z][a-z]*%d*$") ~= nil and ftn ~= "System.Object"
                if not SKIP_NAMES[fd:get_name()] and not SKIP_TYPES[ftn] and fd:get_name():sub(1, 1) ~= "<"
                    and (plain or not SHALLOW[tn]) then f[#f + 1] = { fd:get_name(), ftn, fd } end
            end
        end
    end
    FIELDS[tn] = f
    return f
end

local function value_text(v, depth, maxd)
    local tv = type(v)
    if tv == "nil" then return "-" end
    if tv == "boolean" then return v and "1" or "0" end
    if tv == "number" then
        if v == math.floor(v) and math.abs(v) < 2^53 then return string.format("%d", v) end
        return string.format("%.3f", v)
    end
    if tv == "string" then return v end
    if tv == "userdata" then
        local td = safe(v.get_type_definition, v)
        local tn = td and td:get_full_name() or "?"
        if SKIP_TYPES[tn] then return "" end
        if tn:find("List`1", 1, true) or tn:find("%[%]$") then
            local n = safe(v.call, v, "get_Count") or safe(v.call, v, "get_Length") or 0
            if depth >= maxd then return "[#" .. n .. "]" end
            local parts = {}
            for i = 0, n - 1 do
                local it = safe(v.call, v, "get_Item", i)
                if it == nil then it = safe(v.call, v, "Get", i) end
                parts[#parts + 1] = value_text(it, depth + 1, maxd)
            end
            return "[" .. table.concat(parts, ",") .. "]"
        end
        if depth >= maxd then return "{}" end
        return "{" .. coop8_check_state(v, depth + 1, maxd) .. "}"
    end
    return tostring(v)
end

-- the record's state: "field=value;" in a fixed order, without Guids, names of sections, positions or rotations
function coop8_check_state(rec, depth, maxd)
    depth = depth or 0
    local td = safe(rec.get_type_definition, rec)
    if not td then return "" end
    maxd = maxd or (SHALLOW[td:get_full_name()] and 0 or 3)
    local out = {}
    for _, f in ipairs(fields_of(td)) do
        local ok, v = pcall(f[3].get_data, f[3], rec)
        out[#out + 1] = f[1] .. "=" .. (ok and value_text(v, depth, maxd) or "?") .. ";"
    end
    return table.concat(out)
end

function coop8_check_hash(s)      -- 32-bit FNV-1a
    local h = 2166136261
    for i = 1, #s do h = ((h ~ s:byte(i)) * 16777619) & 0xffffffff end
    return h
end

-- ---------------------------------------------------------------- the census

local function holder() return safe(function() return sdk.find_type_definition("app.GlobalService"):get_method("get_sSaveMarkerHolder"):call(nil) end) end

local function entry_of(rec, stored)
    local key = coop8_check_key(safe(rec.get_field, rec, "SaveGuid"))
    if not key then return nil end
    local td = safe(rec.get_type_definition, rec)
    local state = coop8_check_state(rec)
    -- (the object's name and place are looked up only for a record that differs: coop8_check_where)
    return key, { kind = td and td:get_full_name() or "?", state = state, hash = coop8_check_hash(state), stored = stored }
end

-- the save markers' components (several per marker, several markers per object)
local function marker_comps(l, i, out)
    local m = safe(l.call, l, "get_Item", i)
    local units = m and safe(m.get_field, m, "SaveSection")
    local nu = units and safe(units.call, units, "get_Count") or 0
    for k = 0, nu - 1 do
        local u = safe(units.call, units, "get_Item", k)
        local cl = u and safe(u.get_field, u, "SaveComponent")
        local nc = cl and safe(cl.call, cl, "get_Count") or 0
        for j = 0, nc - 1 do out[#out + 1] = safe(cl.call, cl, "get_Item", j) end
    end
end

-- the object's name and place, for a record that differs (asked for in CK.want_where, filled at the next census)
local function where_of(c)
    local go = safe(c.call, c, "get_GameObject")
    local name = go and safe(go.call, go, "get_Name")
    local tr = go and safe(go.call, go, "get_Transform")
    local p = tr and safe(tr.call, tr, "get_Position")
    return { name = name and tostring(name) or "?", pos = p and { p.x, p.y, p.z } or nil }
end

local BT_TYPE = sdk.typeof("via.behaviortree.BehaviorTree")
local function add_comp(into, c, mi)
    if not c then return end
    local rec = safe(c.call, c, "GetSaveSection")
    if not rec then return end
    local key, e = entry_of(rec, false)
    if key then
        into[key] = e
        e.mi = mi
        -- a saved prop: whether its tree looks untouched (coop8_gimmicks' rule), for "done beats untouched"
        if e.kind == "app.SaveDataSection_PropsBehaviorTree" and coop8_gimmick_untouched then
            local go = safe(c.call, c, "get_GameObject")
            local bt = go and safe(go.call, go, "getComponent(System.Type)", BT_TYPE)
            local st = bt and (safe(bt.call, bt, "getTreeCount") or 0) > 0 and safe(bt.call, bt, "getCurrentNodeName", 0)
            if st then e.u = coop8_gimmick_untouched(st) and "1" or "0" end
        end
        if CK.want_where[key] then CK.where[key], CK.want_where[key] = where_of(c), nil end
    end
end

local function add_stored(into, rec, si)
    local key, e = entry_of(rec, true)
    if key and not into[key] then into[key], e.si = e, si end   -- a loaded record wins over a stored copy of it
end

-- Loaded saved objects that no save marker lists (bots 2026-12-07, slot 3: 9 of 42 doors, 39 of 75 props, 16 of 123
-- saved trees, 11 of 73 item spots, 4 of 17 spawn spots): their only record in the holder is the stored copy from
-- when their area was last unloaded, so their changes stayed invisible (a bolt unlocked here still read locked).
-- Read from the scene by kind, one kind a frame, the whole list in that frame (components aren't kept); a
-- component's key is kept by its address and its object's (as coop8_gimmicks does), dropped every 30 s and at loads.
local LIVE_TYPES = { "app.DoorBehavior", "app.PropsConfigure", "app.PropsBehaviorTreeSave", "app.Spawn.ItemSpawnInfo",
    "app.Spawn.PropsSpawnInfo" }
local GET_GO = sdk.find_type_definition("via.Component"):get_method("get_GameObject")
local function scene_list(tn)
    local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local arr = scene and safe(function() return scene:call("findComponents(System.Type)", sdk.typeof(tn)) end)
    return arr and safe(coop8_elements, arr) or {}
end
local function addr_of(c)
    local ok, go = pcall(GET_GO.call, GET_GO, c)
    local a = safe(c.get_address, c)
    return (ok and go and a) and (a .. ":" .. go:get_address()) or nil
end
local function key_by_addr(c, now)
    if now - (CK.addr_t or -100) > 30 then CK.addr_key, CK.addr_t = {}, now end
    local a = addr_of(c)
    if not a then return nil end
    local key = CK.addr_key[a]
    if key == nil then
        local rec = safe(c.call, c, "GetSaveSection")
        key = rec and coop8_check_key(safe(rec.get_field, rec, "SaveGuid")) or false
        CK.addr_key[a] = key
    end
    return key or nil
end
-- one kind's list from position `from`, reading at most `max` records in full (nil: all); returns where it stopped
-- (nil: the end). A census reads each kind over a few frames: a search costs 0.2-0.4 ms, a record ~0.05 ms
-- (bot B, 2026-12-07: 39 unlisted props in one frame took ~3 ms).
local function live_kind(out, ti, now, from, max)
    local list = scene_list(LIVE_TYPES[ti])
    local n = 0
    for i = from or 1, #list do
        local c = list[i]
        local key = key_by_addr(c, now)
        local e = key and out[key]
        if key and (not e or e.stored) then
            if max and n >= max then return i end
            add_comp(out, c, nil)
            n = n + 1
            local ne = out[key]
            if ne and not ne.stored then ne.ti = ti end
        end
    end
    return nil
end

function coop8_check_census_now()
    local out = {}
    local h = holder()
    if not h then return out end
    local l = safe(h.get_field, h, "SaveMarkerList")
    for i = 0, (l and safe(l.call, l, "get_Count") or 0) - 1 do
        local comps = {}
        marker_comps(l, i, comps)
        for _, c in ipairs(comps) do add_comp(out, c, i) end
    end
    local rs = safe(h.get_field, h, "SaveRoomDataList")
    for i = 0, (rs and safe(rs.call, rs, "get_Count") or 0) - 1 do add_stored(out, safe(rs.call, rs, "get_Item", i), i) end
    for ti = 1, #LIVE_TYPES do live_kind(out, ti, os.clock()) end
    return out
end

function coop8_check_story()
    local out = {}
    local lfm = sdk.get_managed_singleton("app.LevelFlowManager")
    local d = lfm and safe(lfm.get_field, lfm, "ProgressiveNumberList")
    local entries = d and (safe(d.get_field, d, "_entries") or safe(d.get_field, d, "entries"))
    for i = 0, (entries and safe(entries.call, entries, "get_Length") or 0) - 1 do
        local e = safe(entries.call, entries, "Get", i)
        local k = e and safe(e.get_field, e, "key")
        if k then out[tostring(k)] = safe(e.get_field, e, "value") end
    end
    return out
end

-- ===== rules: which fields are fixed, and whose value wins =====
-- progress fields: the value further along wins in both games ("true"/"false" = that side of a "1"/"0" wins;
-- "higher"/"lower" for numbers)
local PROGRESS = {
    ["app.SaveDataSection_PropsConfigure.Broken"] = "true",
    ["app.SaveDataSection_PropsConfigure.GimmickSuccess"] = "true",
    ["app.SaveDataSection_PropsConfigure.GimmickProgress"] = "higher",
    ["app.PhysicsRigidbody.SaveDataRigidbody.IsBroken"] = "true",
    ["app.Spawn.SaveDataSection_ItemSpawnInfo.IsCompleted"] = "true",
    ["app.Spawn.SaveDataSection_ItemSpawnInfo.ItemStackNum"] = "lower",
    ["app.SaveDataSection_Door.InnerLock"] = "false",
    ["app.SaveDataSection_InteractOnceSave.PastInteract"] = "true",
    -- (my call, 2026-12-07: a crate's or cage's break is saved on its spawn spot, not on the pooled crate; bots)
    ["app.Spawn.SaveDataSection_PropsSpawnInfo.IsBroken"] = "true",
    -- (Shadows of Rose: mold spread over an area; the event is coop8_rose.lua's "mold")
    ["app.SpreadMadTerritory.SaveData.IsSpreaded"] = "true",
}
-- back-and-forth states: the host's value wins (behaviour trees: a done-looking state beats an untouched one first)
local HOST_FIELDS = {
    ["app.SaveDataSection_Door.FixedUntilPlayerApproachDoorStateHash"] = true,
    ["app.SaveDataSection_Door.FixedUntilPlayerApproachIsOpenFront"] = true,
    ["app.SaveDataSection_Door.IsFixState"] = true,
    ["app.SaveDataSection_Door.FixStateHash"] = true,
    ["app.SaveDataSection_Door.FixStateDir"] = true,
    -- (my call, 2026-12-07: a door's open state spans these too; a stored door written without them loaded shut)
    ["app.SaveDataSection_Door.IsFixedUntilPlayerApproach"] = true,
    ["app.SaveDataSection_Door.IsOverrideAngle"] = true,
    ["app.SaveDataSection_Door.OverrideAngle"] = true,
}
local HOST_KINDS = { ["app.SaveDataSection_PropsBehaviorTree"] = true }
-- reported only (coop8_enemies and the story own these), as is any kind or field in no table above
local REPORT_KINDS = {
    ["app.Spawn.SaveDataSection_EnemySpawnInfo"] = true,
    ["app.GenerateZone.SaveSection_GenerateZone"] = true,
    ["app.SaveSection_PlayerReactionArea"] = true,
}
local REPORT_PREFIX = { "app.GenerateZoneInfluenceTrigger." }

-- "progress" | "host" | "own" | "report"; "own" (each player's own items) is decided per record by the drivers
function coop8_check_class(kind, field)
    kind = tostring(kind or "")
    if REPORT_KINDS[kind] then return "report" end
    for _, p in ipairs(REPORT_PREFIX) do if kind:sub(1, #p) == p then return "report" end end
    local kf = kind .. "." .. tostring(field or "")
    if PROGRESS[kf] then return "progress" end
    if HOST_FIELDS[kf] or HOST_KINDS[kind] then return "host" end
    return "report"
end

-- "ours" | "theirs" | "same": whose value both games should end with; ctx = { host, ours_untouched,
-- theirs_untouched, baseline } (baseline: the first exchange after a drop-in, where the host's world wins)
function coop8_check_winner(class, kind, field, ours, theirs, ctx)
    ours, theirs, ctx = tostring(ours), tostring(theirs), ctx or {}
    if ours == theirs then return "same" end
    if class == "report" or class == "own" then return "ours" end
    local host_side = ctx.host and "ours" or "theirs"
    if ctx.baseline then return host_side end
    if class == "progress" then
        local rule = PROGRESS[tostring(kind) .. "." .. tostring(field)]
        if rule == "true" or rule == "false" then
            local want = rule == "true" and "1" or "0"
            if ours == want then return "ours" end
            if theirs == want then return "theirs" end
            return host_side
        end
        local a, b = tonumber(ours), tonumber(theirs)
        if not (a and b) then return host_side end
        if rule == "higher" then return a > b and "ours" or "theirs" end
        return a < b and "ours" or "theirs"
    end
    if HOST_KINDS[tostring(kind)] then
        if ctx.ours_untouched and not ctx.theirs_untouched then return "theirs" end
        if ctx.theirs_untouched and not ctx.ours_untouched then return "ours" end
    end
    return host_side
end

-- ===== the exchange: what differs between the two games =====
-- After each census (every 5 s): "wsum" = 64 bucket sums (a record's bucket: its key's first two hex digits mod
-- 64) and the story's sum. A bucket that differs: we send its keys and hashes ("wkeys"); the friend answers each key
-- whose hash differs from ours with the whole record ("wrec"), and builds its list the same way from our answers.
-- A key in "wkeys" that we don't have (vanished after a load, or made up) is skipped; a "wrec" for a key we never
-- had (only the friend's game has that record) is listed with ours = nil, one for a key we listed but no longer
-- have is skipped. A bucket whose sums agree clears its listed differences. The same answer isn't sent again within
-- 60 s unless something changed (a lasting difference costs nothing more).
local RESEND = 60.0
local FIX_TRIES, FIX_WINDOW, FIX_AGAIN = 3, 60.0, 10.0    -- (the fixes, below; the census end uses FIX_AGAIN)

local function bucket_of(key) return (tonumber(key:sub(1, 2), 16) or 0) % 64 end
local function key_mix(key, hash)        -- order-free sum term of one record
    local k = (tonumber(key:sub(1, 8), 16) or 0) ~ (tonumber(key:sub(25, 32), 16) or 0)
    return ((hash ~ k) * 2654435761) & 0xffffffff
end

-- "field=value;" pieces at the top level (values may nest {..;..} and [..])
local function split_state(state)
    local out, depth, start = {}, 0, 1
    for i = 1, #state do
        local ch = state:sub(i, i)
        if ch == "{" or ch == "[" then depth = depth + 1
        elseif ch == "}" or ch == "]" then depth = depth - 1
        elseif ch == ";" and depth == 0 then
            local piece = state:sub(start, i - 1)
            local f, v = piece:match("^([^=]+)=(.*)$")
            if f then out[#out + 1] = { f, v } end
            start = i + 1
        end
    end
    return out
end
local function enc(v) return (tostring(v):gsub("%%", "%%25"):gsub(" ", "%%20")) end
local function dec(v) return (tostring(v):gsub("%%20", " "):gsub("%%25", "%%")) end

-- the check's own lines go out together once a frame (coop8_send_events: one write of the events file; one write per
-- line cost a census frame 39 ms in bot A, with a dozen fixes and answers due at once)
local function send(text)
    CK.bytes_out = CK.bytes_out + #text
    local kind = text:match("^(%S+)") or "?"
    CK.bytes_by = CK.bytes_by or {}                      -- (by message kind: for the tests and the soak)
    CK.bytes_by[kind] = (CK.bytes_by[kind] or 0) + #text
    CK.outq = CK.outq or {}
    CK.outq[#CK.outq + 1] = coop8_to and coop8_to(coop8_slot, text) or text
end
local function flush()
    local q = CK.outq
    if not q or #q == 0 then return end
    CK.outq = {}
    if coop8_send_events then coop8_send_events(q)
    elseif coop8_send_event then for _, t in ipairs(q) do coop8_send_event(t, true) end end
end
local function linked(now) return coop8_friend_pos == nil or coop8_friend_pos(now) ~= nil end
local function linked_any(now)                     -- anybody this game checks its world with
    local any = false
    every_friend(function() any = any or linked(now) end)
    return any
end

local function story_hash(st)
    local t = {}
    for k, v in pairs(st or {}) do t[#t + 1] = k .. "=" .. tostring(v) end
    table.sort(t)
    return coop8_check_hash(table.concat(t, ";"))
end

-- A census's keys by group (2026-12-23, profile: each group that differed asked every record for its group again, 23 ms in one
-- frame just after a join). Made once per census: a new census is a new table.
coop8_check_bucket_of = bucket_of
function coop8_check_buckets(census)
    if CK.by_of ~= census then
        CK.by_of, CK.by_b = census, {}
        for key in pairs(census) do
            local b = bucket_of(key)
            local t = CK.by_b[b]
            if not t then t = {} CK.by_b[b] = t end
            t[#t + 1] = key
        end
    end
    return CK.by_b
end

local function sums_of(census)
    local s = {}
    for b = 0, 63 do s[b] = 0 end
    for key, e in pairs(census) do
        local b = bucket_of(key)
        s[b] = (s[b] + key_mix(key, e.hash)) & 0xffffffff
    end
    return s
end

-- whose value each differing field should end with: fix = this game takes the friend's value for some field;
-- wins = { field = the friend's value } (a record only one game has, or a field only one has, is reported)
local function plan(key, d)
    local e = CK.census[key]
    local ctx = { host = coop8_enemies_is_host ~= nil and coop8_enemies_is_host() == true,
        ours_untouched = e ~= nil and e.u == "1", theirs_untouched = d.tu == "1", baseline = d.base == true }
    local function class_of(f, v) return (v[1] == nil or v[2] == nil or d.skip) and "report" or coop8_check_class(d.kind, f) end
    -- one object, one direction: a fix sends the whole object's state (the driver's line), so where a progress field
    -- differs, the game further along wins every fixable field of that record; progress both ways: reported
    -- (bots 2026-12-07: the iron door's lock won here and its fixed state won there, and each game sent the other
    -- its whole door)
    local prog = {}
    for f, v in pairs(d.fields) do
        local cl = class_of(f, v)
        if cl == "progress" then prog[coop8_check_winner(cl, d.kind, f, v[1], v[2], ctx)] = true end
    end
    local dir = (prog.ours and prog.theirs and "report") or (prog.ours and "ours") or (prog.theirs and "theirs") or nil
    local fix, wins, how = false, {}, {}
    for f, v in pairs(d.fields) do
        local cl = class_of(f, v)
        if cl == "report" or cl == "own" or dir == "report" then how[f] = "report"
        elseif (dir or coop8_check_winner(cl, d.kind, f, v[1], v[2], ctx)) == "theirs" then
            fix, wins[f], how[f] = true, v[2], "fix"
        else how[f] = "wait friend" end              -- the friend's game takes ours
    end
    return fix, wins, how
end
local function decide(key, d, field)
    local _, _, how = plan(key, d)
    if how[field] == "fix" and coop8_check_mode() ~= "fix" then return "report" end
    if how[field] == "fix" and d.wait then return "wait " .. d.wait end
    return how[field] or "report"
end
function coop8_check_decide(key, field) local d = CK.diff[key] return d and decide(key, d, field) or nil end

-- counts for the summary and the Session line: differs, fixed (since the link started), waiting (to be fixed
-- here), reported (a field left to the log: unclassified, own, skipped, given up)
function coop8_check_status(now)
    now = now or os.clock()
    local STATUS = CK.status or { t = -100 }
    if now - STATUS.t < 1.0 and now >= STATUS.t then return STATUS end
    local differs, waiting, reported = 0, 0, 0
    for key, d in pairs(CK.diff) do
        differs = differs + 1
        local ok, fix, _, how = pcall(plan, key, d)
        local rep = d.skip or d.gave_up
        if ok and not rep then for _, h in pairs(how) do if h == "report" then rep = true end end end
        if rep then reported = reported + 1 elseif ok and fix then waiting = waiting + 1 end
    end
    STATUS = { t = now, differs = differs, fixed = CK.fixed or 0, waiting = waiting, reported = reported }
    CK.status = STATUS
    return STATUS
end
-- the Session page's line (nil while not linked)
function coop8_check_session_line()
    local now = os.clock()
    if not linked(now) or (coop8_friend_pos and not coop8_friend_pos(now)) then return nil end
    local m = coop8_check_mode()
    if m == "off" then return "World check: off" end
    if m == "report" then return "World check: report only" end
    local s = coop8_check_status(now)
    if s.fixed == 0 and s.waiting == 0 then return "World check: in step" end
    return string.format("World check: %d fixed, %d waiting", s.fixed, s.waiting)
end

local try_fix, apply_record           -- (below, with the fixes)
local clear                           -- (below, with the exchange)
-- the log's lines for new differences, items = { key, the difference, where it is here (or nil) }: one per field; records only
-- the friend's game holds (another area loaded there: hundreds at once, ten fields each) one per kind. Pure.
function coop8_check_log_lines(items, how)
    local out, only, kinds = {}, {}, {}
    for _, it in ipairs(items) do
        local key, d, w = it[1], it[2], it[3]
        if d.ours_missing and not w then
            if not only[d.kind] then only[d.kind] = 0 kinds[#kinds + 1] = d.kind end
            only[d.kind] = only[d.kind] + 1
        else
            local at = w and w.pos and string.format("%.1f,%.1f,%.1f", w.pos[1], w.pos[2], w.pos[3]) or "?,?,?"
            local names = {}
            for f in pairs(d.fields) do names[#names + 1] = f end
            table.sort(names)
            for _, f in ipairs(names) do
                local v = d.fields[f]
                out[#out + 1] = string.format("differs %s %s@%s %s ours=%s friend=%s -> %s", d.kind, d.name, at, f,
                    tostring(v[1]):sub(1, 60), tostring(v[2]):sub(1, 60), how(key, d, f))
            end
        end
    end
    table.sort(kinds)
    for _, k in ipairs(kinds) do out[#out + 1] = string.format("differs %s: %d records only in the friend's game", k, only[k]) end
    return out
end
local function log_new(now)
    local new = {}
    for key, d in pairs(CK.diff) do
        local w = CK.where[key]
        if not d.logged and (w or d.stored or d.ours_missing or now - d.seen_t > 12) then
            d.logged = true
            d.name = w and w.name or (d.stored and "stored" or "?")
            d.pos = w and w.pos or nil
            new[#new + 1] = { key, d, w }
        end
    end
    if #new > 0 then for _, l in ipairs(coop8_check_log_lines(new, decide)) do log(l) end end
end

-- after a drop-in (this game joined the friend's as a guest): its records from before the join don't count (coop8_join's
-- rule: the joiner's save must not move the host's game). At its first census as guest it keeps every record's hash
-- (CK.pre, stored records too, so an area loaded later is covered); a record still at that hash is sent with
-- "~pre=1", and both games judge it with ctx.baseline (the host's value wins). Changed here since: the usual rules.
-- (Final review 2026-12-07: the 11 s window after the friend's first wsum ran out while the joiner's lines were held.)
local function pre_step(now)
    local role = coop8_join_role and coop8_join_role()
    if role ~= "guest" then
        if CK.pre then CK.pre = nil end
        return
    end
    if CK.pre then
        -- changed here since (a load that reverted it counts): never "from before the join" again, even back at its
        -- value (bots 2026-12-07: a door re-locked by a load and unlocked again matched the snapshot)
        for key, h in pairs(CK.pre) do
            local e = CK.census[key]
            if e and e.hash ~= h then CK.pre[key] = nil end
        end
        return
    end
    CK.pre = {}
    local n = 0
    for key, e in pairs(CK.census) do CK.pre[key] = e.hash n = n + 1 end
    log("joined as a guest: " .. n .. " records from before the join take the host's world until changed here")
end
local function is_pre(key, e) return CK.pre ~= nil and e ~= nil and CK.pre[key] == e.hash end

-- (the friends in turn: a new link or role; then our own world, once; then each friend's differences and what we send them)
local function census_link(now)
    local is_linked = linked(now) and (coop8_friend_pos == nil or coop8_friend_pos(now) ~= nil)
    if is_linked and not CK.was_linked then CK.fixed = 0 end          -- counts since the link started
    -- a new link or a new role (a joiner become guest): what was sent before may never have arrived, send it again
    local role = coop8_join_role and coop8_join_role() or "-"
    if (is_linked and not CK.was_linked) or role ~= CK.role_was then
        CK.sent_wkeys, CK.sent_wrec, CK.wsum_sent = {}, {}, nil
    end
    CK.was_linked, CK.role_was = is_linked, role
end
local function fixing_here(key, now)
    local d = CK.diff[key]
    return d ~= nil and d.wfix_t ~= nil and now - d.wfix_t < FIX_AGAIN + CENSUS_EVERY
end
local census_friend
function coop8_check_on_census(now, old)
    if coop8_check_mode() == "off" then return end
    every_friend(census_link, now)
    CK.sums = sums_of(CK.census)
    CK.story_hash = story_hash(CK.story)
    -- our own changes: a record whose state changed since the last census, unless our fix did it
    for key, e in pairs(CK.census) do
        local o = old and old[key]
        if o and o.hash ~= e.hash then
            local ours = true
            every_friend(function() if fixing_here(key, now) then ours = false end end)
            if ours then CK.changed_t[key] = now end
        end
    end
    for key, t in pairs(CK.changed_t) do if now - t > 60 then CK.changed_t[key] = nil end end
    pre_step(now)
    every_friend(census_friend, now)
    CK.fix_due = true                                   -- the fixes: the next frame (coop8_check_fix_pass)
end
census_friend = function(now)
    local is_linked = CK.was_linked
    -- our side of each known difference, from this census (a fix that took shows now, not at the friend's next wrec)
    for key, d in pairs(CK.diff) do
        local e = CK.census[key]
        if e and d.fields then
            local ours = {}
            for _, fv in ipairs(split_state(e.state)) do ours[fv[1]] = fv[2] end
            local left = 0
            for f, v in pairs(d.fields) do
                if v[2] ~= nil and ours[f] == v[2] then d.fields[f] = nil else v[1] = ours[f] left = left + 1 end
            end
            if left == 0 then clear(key) end
        end
    end
    if is_linked and now - (CK.summary_t or -1e9) >= SUMMARY_EVERY then
        CK.summary_t = now
        local s = coop8_check_status(now + 2)          -- (fresh counts)
        log(string.format("summary differs=%d fixed=%d waiting=%d reported=%d (%s)", s.differs, s.fixed, s.waiting,
            s.reported, coop8_check_mode()))
    end
    if not linked(now) or (coop8_settled and not coop8_settled(now)) then return end
    local t = {}
    for b = 0, 63 do t[#t + 1] = b .. ":" .. CK.sums[b] end
    t[#t + 1] = "s:" .. CK.story_hash
    if CK.chapter then t[#t + 1] = "c:" .. CK.chapter end
    local text = "wsum " .. table.concat(t, " ")
    -- (sent when it changed, or every WSUM_AGAIN s: the friend's answer to an unchanged one is throttled anyway)
    if text ~= CK.wsum_sent or now - (CK.wsum_t or -1e9) >= WSUM_AGAIN then
        CK.wsum_sent, CK.wsum_t = text, now
        send(text)
    end
end

function coop8_check_diffs() return CK.diff end
-- the fixes for every difference, then the new log lines: a frame of their own after a census end
function coop8_check_fix_pass(now)
    CK.fix_due = nil
    every_friend(function()
        for key, d in pairs(CK.diff) do pcall(try_fix, key, d, now) end
        log_new(now)
    end)
end

local function at_of(d)
    return (d.name or "?") .. "@" .. (d.pos and string.format("%.1f,%.1f,%.1f", d.pos[1], d.pos[2], d.pos[3]) or "?,?,?")
end
clear = function(key)
    local d = CK.diff[key]
    if not d then return end
    CK.diff[key] = nil
    if d.wfix_t then
        for f, v in pairs(d.wins or {}) do
            local was = d.from and d.from[f]
            log(string.format("fixed %s %s %s %s->%s (%s)", d.kind, at_of(d), f, tostring(was):sub(1, 60), tostring(v):sub(1, 60),
                d.stored and "stored" or "loaded"))
        end
        CK.fixed = (CK.fixed or 0) + 1
    end
end

local function on_wsum(rest, now)
    if CK.census_t <= 0 then return end
    for b, h in rest:gmatch("(%d+):(%d+)") do
        b, h = tonumber(b), tonumber(h)
        if CK.sums[b] == h then
            for key in pairs(CK.diff) do if bucket_of(key) == b then clear(key) end end
        else
            local pair = tostring(CK.sums[b]) .. ":" .. h
            local last = CK.sent_wkeys[b]
            if not last or last.pair ~= pair or now - last.t > RESEND then
                CK.sent_wkeys[b] = { pair = pair, t = now }
                local t, mine = {}, {}
                for _, key in ipairs(coop8_check_buckets(CK.census)[b] or {}) do
                    local e = CK.census[key]
                    -- (a key's first 8 hex and the hash in hex: ~17 bytes, was ~43; bots 2026-12-07: wkeys were
                    -- 18 KB/min of a walking bot's 22; within a bucket of ~13 records 8 hex don't collide)
                    if e then t[#t + 1] = key:sub(1, 8) .. ":" .. string.format("%x", e.hash) mine[key] = true end
                end
                CK.my_wkeys[b] = mine
                send("wkeys " .. b .. (#t > 0 and (" " .. table.concat(t, " ")) or ""))
            end
        end
    end
    CK.friend_chapter = rest:match("c:(%S+)")
    local sh = tonumber(rest:match("s:(%d+)"))
    if sh then
        CK.story_same = sh == CK.story_hash
        if not CK.story_same and (CK.story_sent ~= CK.story_hash or now - (CK.story_sent_t or -100) > RESEND) then
            CK.story_sent, CK.story_sent_t = CK.story_hash, now
            local t = {}
            for k, v in pairs(CK.story or {}) do t[#t + 1] = k .. "=" .. tostring(v) end
            table.sort(t)
            send("wstory " .. table.concat(t, " "))
        end
    end
end

local function wrec_text(key, e, extra)
    local t = {}
    for _, fv in ipairs(split_state(e.state)) do t[#t + 1] = fv[1] .. "=" .. enc(fv[2]) end
    if e.u then t[#t + 1] = "~u=" .. e.u end
    local c = CK.changed_t[key]                       -- our own change to it: how long ago (s), for the friend's guard
    if c then t[#t + 1] = string.format("~c=%.0f", math.max(0, os.clock() - c)) end
    if is_pre(key, e) then t[#t + 1] = "~pre=1" end    -- from before the join (this game is the guest)
    if extra then t[#t + 1] = extra end
    return "wrec " .. key .. " " .. e.kind .. (#t > 0 and (" " .. table.concat(t, " ")) or "")
end

local function on_wkeys(b, rest, now)
    if CK.census_t <= 0 then return end
    b = tonumber(b)
    local theirs = {}
    for k8, h in rest:gmatch("(%x+):(%x+)") do theirs[k8] = tonumber(h, 16) end
    for _, key in ipairs(coop8_check_buckets(CK.census)[b] or {}) do
        local e = CK.census[key]
        if e then
            local th = theirs[key:sub(1, 8)]
            if th == e.hash then clear(key) else
                local pair = e.hash .. ":" .. tostring(th)
                local last = CK.sent_wrec[key]
                if not last or last.pair ~= pair or now - last.t > RESEND then
                    CK.sent_wrec[key] = { pair = pair, t = now }
                    send(wrec_text(key, e))
                end
            end
        end
    end
    -- keys only the friend listed: we have no record of them (vanished or theirs only): nothing to answer
end

local function on_wrec(key, kind, rest, now)
    local e = CK.census[key]
    if not e then
        local mine = CK.my_wkeys[bucket_of(key)]
        if mine and mine[key] then return end              -- we listed it, then it vanished (a load): skip
    end
    local theirs, order, meta = {}, {}, {}
    for f, v in rest:gmatch("([^%s=]+)=(%S*)") do
        if f:sub(1, 1) == "~" then meta[f] = v else theirs[f] = dec(v) order[#order + 1] = f end
    end
    local fields, n = {}, 0
    if e then
        local ours = {}
        for _, fv in ipairs(split_state(e.state)) do ours[fv[1]] = fv[2] end
        for _, f in ipairs(order) do
            if ours[f] ~= theirs[f] then fields[f] = { ours[f], theirs[f] } n = n + 1 end
        end
        for f, v in pairs(ours) do if theirs[f] == nil then fields[f] = { v, nil } n = n + 1 end end
    else
        for _, f in ipairs(order) do fields[f] = { nil, theirs[f] } n = n + 1 end
    end
    if n == 0 then clear(key) return end
    local d = CK.diff[key]
    if not d then
        d = { kind = e and e.kind or kind, seen_t = now, stored = e and e.stored or false, ours_missing = e == nil }
        CK.diff[key] = d
        if e and not e.stored then CK.want_where[key] = true end
    end
    -- a field whose values changed is a new difference: logged again
    for f, v in pairs(fields) do
        local old = d.fields and d.fields[f]
        if not old or old[1] ~= v[1] or old[2] ~= v[2] then d.logged = false end
        if old and old[2] ~= v[2] then d.friend_change_t = now end
    end
    coop8_check_values_changed(d, fields)
    d.fields = fields
    d.tu = meta["~u"]
    d.base = meta["~pre"] == "1" or is_pre(key, e)    -- a guest's record from before the join: the host's value wins
    local c = tonumber(meta["~c"])                    -- the friend's own change, that long ago
    if c and now - c > (d.friend_change_t or -1e9) then d.friend_change_t = now - c end
    if meta["~fix"] then apply_record(key, d, now, meta["~ask"] == "1") else try_fix(key, d, now) end
end

-- A difference left (a fix fight, or a fix that changed nothing) whose values then change is a new one: tried again
-- (it stayed left while any difference remained; audit 2026-12-18). d.tries is kept: a fight is left again at once.
-- One left because its driver doesn't share it, or it can't be set here, stays left. (d: the record before `fields`.)
function coop8_check_values_changed(d, fields)
    if not (d.fields and (d.gave_up or d.skip_retry)) then return false end
    local changed = false
    for f, v in pairs(fields) do
        local old = d.fields[f]
        if old and (old[1] ~= v[1] or old[2] ~= v[2]) then changed = true end
    end
    if not changed then return false end
    d.gave_up, d.sig = nil, nil
    if d.skip_retry then d.skip, d.skip_retry = nil, nil end
    return true
end

-- ===== fixes =====
-- The game that should take the friend's value (plan) sends "wfix <key>"; the friend answers with its driver's own
-- event for that object (coop8_world / coop8_gimmicks / coop8_items: the same line they send for a change), which
-- the driver here applies as any event; "wskip <key>" when the driver doesn't share that object (the skip list: one
-- rule for the drivers and the check); or the record itself ("wrec ... ~fix=1") when no driver claims it, and this
-- game sets the winning fields with the game's own calls (coop8_check_fix_props). A difference that clears after
-- a fix is logged "fixed"; one fixed 3 times in 60 s is left (two games fighting over it) and logged.

-- ===== guards: a fix waits (never dropped) and is checked again at each census =====
local NEAR, NEAR_Y = 4.0, 3.0        -- m: either player this close to the object (a door: its keep-open box, from the hinge)
local FRESH = 10.0                   -- s after either game's own change to the object (the event sync gets first go)
local RATE = 4                       -- fixes a second at most
-- Pure. st = { story_same, same_chapter, near_ours, near_friend, interacting, scene, loading, menu, own_change_t,
-- friend_change_t, fixes_last_s, fixed_count_60s } -> true | false, why
-- (cheapest first: the game's state is read only as far as needed, see guard_state; the menu screen costs ~2.8 ms)
function coop8_check_may_fix(entry, now, st)
    if not st.story_same then return false, "story" end
    if not st.same_chapter then return false, "chapter" end
    if now - (st.own_change_t or -1e9) < FRESH or now - (st.friend_change_t or -1e9) < FRESH then return false, "fresh" end
    if (st.fixed_count_60s or 0) >= FIX_TRIES then return false, "fight" end
    if (st.fixes_last_s or 0) >= RATE then return false, "rate" end
    if st.near_ours or st.near_friend then return false, "near" end
    if st.interacting then return false, "busy" end
    if st.scene then return false, "scene" end
    if st.loading then return false, "load" end
    if st.menu then return false, "menu" end
    return true
end
local function near(p, x, y, z)
    return p ~= nil and x ~= nil and (p[1] - x) ^ 2 + (p[3] - z) ^ 2 <= NEAR * NEAR and math.abs(p[2] - y) <= NEAR_Y
end
local function our_player()
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local go = pm and safe(pm.get_field, pm, "<Player>k__BackingField")
    if not go then return nil end
    local p = safe(function() return go:call("get_Transform"):call("get_Position") end)
    local mo = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local l0 = mo and safe(mo.call, mo, "getLayer", 0)
    return p and { x = p.x, y = p.y, z = p.z, jacked = l0 ~= nil and safe(l0.call, l0, "get_Jacked") == true }
end
local function fixes_last_s(now)
    local n = 0
    for _, t in ipairs(CK.fix_times or {}) do if now - t < 1.0 then n = n + 1 end end
    return n
end
-- what holds for every difference this frame (read once: a census end checks every difference)
local SIT = { t = nil }
-- (each read on first use, once a frame)
local SIT_READ = {
    me = function(now) return our_player() or false end,
    f = function(now) return coop8_friend_pos and coop8_friend_pos(now) or false end,
    scene = function(now) return coop8_cutscene_running ~= nil and coop8_cutscene_running(now) == true end,
    event = function(now) return coop8_event_running ~= nil and coop8_event_running(now) == true end,
    loading = function(now) return coop8_settled ~= nil and not coop8_settled(now) end,
    menu = function(now) return coop8_menu_game_screen ~= nil and coop8_menu_game_screen(now) ~= nil end,
}
local function situation(now)
    if SIT.t == now and SIT.k == coop8_slot then return SIT end
    SIT = setmetatable({ t = now, k = coop8_slot }, { __index = function(t, k)
        local r = SIT_READ[k]
        if not r then return nil end
        local v = r(now)
        rawset(t, k, v)
        return v
    end })
    return SIT
end
-- the guard state for one difference now (situation only: counts = false leaves the rate/fight counts out)
local function guard_state(key, d, now, counts)
    local e = CK.census[key]
    local w = CK.where[key]
    local pos = (e and not e.stored) and (w and w.pos) or nil
    local sit = situation(now)
    local h = d.tries or {}
    local n60 = 0
    for _, t in ipairs(h) do if now - t <= FIX_WINDOW then n60 = n60 + 1 end end
    local lazy = {     -- the game's state, read only if may_fix gets that far
        -- a loaded object whose place isn't known yet counts as near (the next census finds it)
        near_ours = function()
            local me = sit.me
            return (e ~= nil and not e.stored and pos == nil) or (pos ~= nil and me and near(pos, me.x, me.y, me.z)) or false
        end,
        near_friend = function() local f = sit.f return pos ~= nil and f and near(pos, f.px, f.py, f.pz) or false end,
        interacting = function() local me = sit.me return (me and me.jacked) or (sit.event and not sit.scene) or false end,
        scene = function() return sit.scene end,
        loading = function() return sit.loading end,
        menu = function() return sit.menu end,
    }
    return setmetatable({
        story_same = CK.story_same ~= false,
        same_chapter = CK.friend_chapter == nil or CK.chapter == nil or CK.friend_chapter == CK.chapter,
        own_change_t = CK.changed_t[key], friend_change_t = d.friend_change_t,
        fixes_last_s = counts and fixes_last_s(now) or 0, fixed_count_60s = counts and n60 or 0,
    }, { __index = function(t, k) local f = lazy[k] if not f then return nil end local v = f() rawset(t, k, v) return v end })
end
local DRIVER_OF = {
    ["app.SaveDataSection_Door"] = function() return coop8_world_event_for end,
    ["app.SaveDataSection_PropsBehaviorTree"] = function() return coop8_gimmicks_event_for end,
    ["app.SaveDataSection_PropsConfigure"] = function() return coop8_gimmicks_event_for end,
    ["app.PhysicsRigidbody.SaveDataRigidbody"] = function() return coop8_gimmicks_event_for end,
    ["app.Spawn.SaveDataSection_ItemSpawnInfo"] = function() return coop8_items_event_for end,
    ["app.Spawn.SaveDataSection_PropsSpawnInfo"] = function() return coop8_gimmicks_event_for end,
    ["app.SaveDataSection_InteractOnceSave"] = function() return coop8_gimmicks_event_for end,
}
-- kinds whose driver may keep an object to each game (each player's own items, passages, muted props, cutscene
-- actors, the tutorial crate): fixed only once the winner's loaded copy has asked its driver; stored on the winner's
-- side or unclaimed: "wlater" (final review 2026-12-07: a stored record's fix skipped the skip list)
local SKIP_KINDS = {
    ["app.SaveDataSection_PropsBehaviorTree"] = true, ["app.SaveDataSection_PropsConfigure"] = true,
    ["app.PhysicsRigidbody.SaveDataRigidbody"] = true, ["app.Spawn.SaveDataSection_ItemSpawnInfo"] = true,
    ["app.Spawn.SaveDataSection_PropsSpawnInfo"] = true, ["app.SaveDataSection_InteractOnceSave"] = true,
}

-- a loaded record's component, found again now by its key (where the census saw it first, else every marker)
local function find_comp(key)
    local e = CK.census[key]
    if e and e.stored then return nil end
    local h = holder()
    local l = h and safe(h.get_field, h, "SaveMarkerList")
    local n = l and safe(l.call, l, "get_Count") or 0
    local function look(i)
        local comps = {}
        marker_comps(l, i, comps)
        for _, c in ipairs(comps) do
            local rec = safe(c.call, c, "GetSaveSection")
            if rec and coop8_check_key(safe(rec.get_field, rec, "SaveGuid")) == key then return c end
        end
    end
    if e and e.ti then                                   -- (a loaded object no marker lists)
        local now = os.clock()
        for _, c in ipairs(scene_list(LIVE_TYPES[e.ti])) do
            if key_by_addr(c, now) == key then
                -- (pooled crates and cages move to another spot within the cache's 30 s: the key read again)
                local rec = safe(c.call, c, "GetSaveSection")
                if rec and coop8_check_key(safe(rec.get_field, rec, "SaveGuid")) == key then return c end
                CK.addr_key = {}
            end
        end
        return nil
    end
    if e and e.mi and e.mi < n then
        local c = look(e.mi)
        if c then return c end
    end
    for i = 0, n - 1 do
        local c = look(i)
        if c then return c end
    end
    return nil
end
coop8_check_find = find_comp

-- a stored record (an object in an area not loaded here), found again now by its key
local function find_stored(key)
    local e = CK.census[key]
    local h = holder()
    local rs = h and safe(h.get_field, h, "SaveRoomDataList")
    local n = rs and safe(rs.call, rs, "get_Count") or 0
    local function look(i)
        local r = safe(rs.call, rs, "get_Item", i)
        if r and coop8_check_key(safe(r.get_field, r, "SaveGuid")) == key then return r end
    end
    if e and e.si and e.si < n then
        local r = look(e.si)
        if r then return r end
    end
    for i = 0, n - 1 do
        local r = look(i)
        if r then return r end
    end
    return nil
end

-- a value as its field's type (plain System types only): nil when it can't be written
local function typed(tn, v)
    if tn == "System.Boolean" then                 -- ("?" / "-": a failed read is never written)
        if v == "1" then return true elseif v == "0" then return false end
        return nil
    end
    local n = tonumber(v)
    if n == nil then return nil end
    if tn == "System.Single" or tn == "System.Double" then return n + 0.0 end
    if tn:find("^System%.U?Int%d+$") or tn == "System.Byte" or tn == "System.SByte" then return math.tointeger(n) end
    return nil
end

-- winning fields written into a stored record: the game's own load applies them when the area loads here
-- (a door written open loaded open: dev/re8_coop_map/world.md)
function coop8_check_write_stored(rec, wins)
    local td = safe(rec.get_type_definition, rec)
    if not td then return false end
    local types = {}
    for _, f in ipairs(fields_of(td)) do types[f[1]] = f[2] end
    local all = true
    for f, v in pairs(wins) do
        local x = types[f] and typed(types[f], v)
        if x == nil or not pcall(rec.set_field, rec, f, x) then all = false end
    end
    return all
end

-- one field of a loaded prop set the game's way: PropsConfigure (its props order) or a PhysicsRigidbody
function coop8_check_fix_props(c, field, value)
    if not c then return false end
    local tn = safe(function() return c:get_type_definition():get_full_name() end)
    if tn == "app.PropsConfigure" then
        local order = safe(c.call, c, "get_order")
        if not order then
            local r = safe(c.call, c, "get_PropsReference")
            order = r and safe(r.call, r, "get_propsOrder")
        end
        if not order then return false end
        if field == "Broken" and value == "1" then return (pcall(order.call, order, "PropsBreakSet", true, true, false, false)) end
        -- (a pushed shelf: the game's order would take our player into the push's event)
        if field == "GimmickSuccess" and coop8_gimmicks_shelf_fix and coop8_gimmicks_shelf_fix(c, value == "1") then return true end
        if field == "GimmickSuccess" and value == "1" then return (pcall(order.call, order, "PropsSuccessGimmickSet", true)) end
        if field == "GimmickProgress" and tonumber(value) then
            return (pcall(order.call, order, "PropsSetProgressGimmick", math.floor(tonumber(value))))
        end
    elseif tn == "app.PhysicsRigidbody" and field == "IsBroken" and value == "1" then
        return (pcall(c.call, c, "setBreakImmediateFromOutSide"))
    elseif tn == "app.SpreadMadTerritory" and field == "IsSpreaded" and value == "1" then
        return coop8_rose_mold_spread ~= nil and coop8_rose_mold_spread(c, "the world check") == true
    end
    return false
end

-- did the friend's value of any field move since our first try? (fields fixed since have left d.fields)
local function theirs_moved(d)
    for f, v in pairs(d.fields or {}) do
        local was = d.theirs0 and d.theirs0[f]
        if was ~= nil and was ~= tostring(v[2]) then return true end
    end
    return false
end
try_fix = function(key, d, now)
    if d.skip or d.gave_up then return end
    if d.later_t and now - d.later_t < RESEND then return end
    if coop8_check_mode() ~= "fix" then d.wait = nil return end      -- Report only / Off: the log has it
    local fix, wins = plan(key, d)
    if not fix then return end
    if d.wfix_t and now - d.wfix_t < FIX_AGAIN then return end
    local h = d.tries or {}
    while #h > 0 and now - h[1] > FIX_WINDOW do table.remove(h, 1) end
    d.tries = h
    local ok, why = coop8_check_may_fix(CK.census[key], now, guard_state(key, d, now, true))
    if not ok then
        if why == "fight" then
            d.gave_up = true
            if not theirs_moved(d) then              -- the friend's value never moved: only part of the fix takes here
                log(string.format("left %s %s: %d tries in %d s, only part of it takes here: reported", d.kind, at_of(d), #h, FIX_WINDOW))
            else
                log(string.format("left %s %s: fixed %d times in %d s and it still differs", d.kind, at_of(d), #h, FIX_WINDOW))
            end
            return
        end
        if d.wait ~= why and d.logged then log(string.format("wait %s %s %s", why, d.kind, at_of(d))) end
        d.wait = why
        return
    end
    d.wait = nil
    -- the last fix changed nothing here (the same values both sides): no way to set it, reported (bots 2026-12-07:
    -- story-held doors kept ajar by a fix state the door driver doesn't send were asked 3 times a minute)
    local sig = {}
    for f, v in pairs(d.fields) do sig[#sig + 1] = f .. "=" .. tostring(v[1]) .. "/" .. tostring(v[2]) end
    table.sort(sig)
    sig = table.concat(sig, ";")
    if #h > 0 and d.sig == sig then
        d.skip, d.skip_retry = true, true
        log(string.format("left %s %s: the fix changed nothing here (no way to set it): reported", d.kind, at_of(d)))
        return
    end
    d.sig = sig
    if #h == 0 then
        d.theirs0 = {}
        for f, v in pairs(d.fields) do d.theirs0[f] = tostring(v[2]) end
    end
    h[#h + 1] = now
    CK.fix_times = CK.fix_times or {}
    while #CK.fix_times > 0 and now - CK.fix_times[1] > 1.0 do table.remove(CK.fix_times, 1) end
    CK.fix_times[#CK.fix_times + 1] = now
    d.wfix_t, d.wins, d.from = now, wins, {}
    for f in pairs(wins) do d.from[f] = d.fields[f] and d.fields[f][1] end
    local e = CK.census[key]
    send("wfix " .. key .. ((e and e.stored) and " s" or ""))       -- stored here: the record is what we can write
end

-- the friend's record answered our wfix: set its winning fields here (a loaded prop, the game's way)
apply_record = function(key, d, now, ask)
    if not d.wfix_t then return end
    local ok, why = coop8_check_may_fix(CK.census[key], now, guard_state(key, d, now, false))
    if not ok then                                   -- something changed since we asked: wait, ask again later
        d.wait, d.wfix_t = why, nil
        if d.tries and #d.tries > 0 then table.remove(d.tries) end
        return
    end
    local e = CK.census[key]
    if ask then           -- the winner couldn't ask its driver: ours says whether this object is shared at all
        local c = e and not e.stored and find_comp(key) or nil
        local get = DRIVER_OF[d.kind]
        local drv = get and get()
        local sh = nil
        if c and drv then sh = drv(c, true) end
        if sh == false then
            d.skip, d.wfix_t = true, nil
            log(string.format("left %s %s: not shared by its driver (each player's own)", d.kind, at_of(d)))
            return
        end
        if sh ~= true then                               -- nobody can say now: asked again later
            d.wfix_t, d.wait, d.sig, d.later_t = nil, "friend can't say", nil, now
            if d.tries and #d.tries > 0 then table.remove(d.tries) end
            return
        end
    end
    if e and e.stored then
        local rec = find_stored(key)
        if rec and coop8_check_write_stored(rec, d.wins or {}) then return end
        log(string.format("no way to write %s %s here (stored): reported", d.kind, at_of(d)))
        d.skip = true
        return
    end
    local c = find_comp(key)
    if not c then return end
    for f, v in pairs(d.wins or {}) do
        local ok = coop8_check_fix_props(c, f, v)
        if not ok then log(string.format("no way to set %s %s %s here: reported", d.kind, at_of(d), f)) d.skip = true end
    end
end

-- our player held by an event (an interaction mid-way: its state is no answer); a player near the object is the
-- loser's guard, checked again when the answer lands ("wapply") - final review 2026-12-07
local function winner_busy(now)
    local sit = situation(now)
    local me = sit.me
    return (me and me.jacked) or (sit.event and not sit.scene) or false
end
local function on_wfix(key, stored_there, now)
    local e = CK.census[key]
    if not e then return end
    local c = (not e.stored) and find_comp(key) or nil
    local get = DRIVER_OF[e.kind]
    if c and winner_busy(now) then send("wlater " .. key .. " b") return end     -- (b: busy, ask again soon)
    local drv = c and get and get()
    if drv then
        local a, b = drv(c)
        if a == false then send("wskip " .. key) return end
        if a then
            -- stored there: the record is what the friend can write (its driver has said it is shared)
            if stored_there then send(wrec_text(key, e, "~fix=1")) return end
            send("wapply " .. key .. " " .. a)              -- (the friend checks its guards again before applying)
            if b then send("wapply " .. key .. " " .. b) end
            return
        end
    end
    if SKIP_KINDS[e.kind] then
        -- not asked here (stored, or the driver can't say now): the friend's own copy is asked ("~ask=1"), if loaded
        if stored_there then send("wlater " .. key) else send(wrec_text(key, e, "~fix=1 ~ask=1")) end
        return
    end
    send(wrec_text(key, e, "~fix=1"))
end

-- the winner can't answer now: its copy stored or its driver unsure (asked again in RESEND s), or busy (the next census)
local function on_wlater(key, busy, now)
    local d = CK.diff[key]
    if not d or not d.wfix_t then return end
    d.wfix_t, d.wait, d.sig = nil, busy and "friend busy" or "friend can't say", nil
    if not busy then d.later_t = now end
    if d.tries and #d.tries > 0 then table.remove(d.tries) end
end

-- the winner's driver line: applied by the drivers here once the guards hold again (it took a round trip)
local function on_wapply(key, line, now)
    local d = CK.diff[key]
    if not d or not d.wfix_t then return end
    local ok, why = coop8_check_may_fix(CK.census[key], now, guard_state(key, d, now, false))
    if not ok then
        d.wait, d.wfix_t = why, nil
        if d.tries and #d.tries > 0 then table.remove(d.tries) end
        return
    end
    for _, h in ipairs(coop8_event_handlers) do pcall(h, line, coop8_slot) end
end

local function on_wskip(key, now)
    local d = CK.diff[key]
    if not d or d.skip then return end
    d.skip = true
    log(string.format("left %s %s: not shared by its driver (each player's own)", d.kind, at_of(d)))
end

local function on_wstory(rest, now)
    local t = {}
    for k, v in rest:gmatch("([^%s=]+)=(%S+)") do t[k] = tonumber(v) or v end
    CK.friend_story, CK.friend_story_t = t, now
end

coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_check_gen ~= GEN or text:sub(1, 1) ~= "w" or coop8_check_mode() == "off" then return end
    if coop8_join_role and coop8_join_role() == "joiner" then return end     -- (its answers would be held back)
    local now = os.clock()
    local ok, err = pcall(function()
        local rest = text:match("^wsum (.*)$")
        if rest then return on_wsum(rest, now) end
        local b, r2 = text:match("^wkeys (%d+) ?(.*)$")
        if b then return on_wkeys(b, r2, now) end
        local key, kind, r3 = text:match("^wrec (%x+) (%S+) ?(.*)$")
        if key then return on_wrec(key, kind, r3, now) end
        rest = text:match("^wstory ?(.*)$")
        if rest then return on_wstory(rest, now) end
        local fk, fs = text:match("^wfix (%x+) ?(s?)$")
        if fk then return on_wfix(fk, fs == "s", now) end
        local sk = text:match("^wskip (%x+)$")
        if sk then return on_wskip(sk, now) end
        local lk, lb = text:match("^wlater (%x+) ?(b?)$")
        if lk then return on_wlater(lk, lb == "b", now) end
        local ak, line = text:match("^wapply (%x+) (.+)$")
        if ak then return on_wapply(ak, line, now) end
    end)
    if not ok then CK.errors = CK.errors + 1 log("exchange error: " .. tostring(err)) end
end

-- one step of the census spread over frames: markers, then stored records; CK.census swaps in when a walk ends
local function census_step(now)
    -- (a load takes the world being walked away: that walk is dropped, review 2026-12-21)
    if coop8_in_play and not coop8_in_play() then CK.walk = nil return end
    local w = CK.walk
    if not w then
        if now - CK.census_t < CENSUS_EVERY then return end
        -- only while linked, and not while joining (the joiner's w* lines are held back: coop8_join_allows)
        if not linked_any(now) or (coop8_join_role and coop8_join_role() == "joiner") then return end
        local h = holder()
        if not h then return end
        w = { h = h, phase = 1, i = 0, out = {}, started = now }
        CK.walk = w
    end
    local t0 = os.clock()
    local phase0 = w.phase .. (w.phase == 3 and ("." .. (w.i <= #LIVE_TYPES and w.i or (w.story and "end" or "story"))) or "")
    local budget = PER_FRAME
    while budget > 0 do
        if w.phase == 1 then
            local l = safe(w.h.get_field, w.h, "SaveMarkerList")
            local n = l and safe(l.call, l, "get_Count") or 0
            if w.i >= n then w.phase, w.i = 2, 0 else
                local comps = {}
                marker_comps(l, w.i, comps)
                for _, c in ipairs(comps) do add_comp(w.out, c, w.i) end
                w.i = w.i + 1
                budget = budget - 2.5 * math.max(1, #comps)     -- (a loaded record ~0.1 ms: rebuilt from its object)
            end
        elseif w.phase == 2 then
            local rs = safe(w.h.get_field, w.h, "SaveRoomDataList")
            local n = rs and safe(rs.call, rs, "get_Count") or 0
            if w.i >= n then w.phase, w.i, w.j = 3, 1, 1 else
                add_stored(w.out, safe(rs.call, rs, "get_Item", w.i), w.i)
                w.i = w.i + 1
                budget = budget - 1
            end
        else                                                     -- loaded objects no marker lists: a kind a frame
            if w.i > #LIVE_TYPES and not w.story then        -- the story and chapter: a frame of their own (~2 ms)
                w.story = coop8_check_story()
                -- the chapter (a scene-wide search, ~1.4 ms) every 30 s: it changes only with a load
                if now - (CK.chapter_t or -1e9) >= 30 or not CK.chapter then
                    CK.chapter_t, CK.chapter_read = now, coop8_current_chapter and safe(coop8_current_chapter) or nil
                end
                w.chapter = CK.chapter_read
                break
            end
            if w.i > #LIVE_TYPES then
                local old = CK.census
                CK.census, CK.census_t, CK.walk = w.out, w.started, nil
                CK.story, CK.chapter = w.story, w.chapter
                if coop8_check_on_census then
                    local ok, err = pcall(coop8_check_on_census, now, old)
                    if not ok then CK.errors = CK.errors + 1 log("census end error: " .. tostring(err)) end
                end
                break
            end
            if budget < PER_FRAME then break end               -- (frames of its own)
            -- one search per kind and census (the search is the cost: 0.4-2 ms; bots 2026-12-07 searched again each
            -- frame of a kind, 2.3 ms a frame), its unlisted records read in the same frame (components aren't kept)
            live_kind(w.out, w.i, now, 1, nil)
            w.i = w.i + 1
            break
        end
    end
    local ms = (os.clock() - t0) * 1000
    if ms > CK.worst_ms then CK.worst_ms = ms end
    CK.worst_by = CK.worst_by or {}                       -- (by phase: 1 markers, 2 stored, 3.<kind>; for the tests)
    if ms > (CK.worst_by[phase0] or 0) then CK.worst_by[phase0] = ms end
    CK.cost_sum, CK.cost_n = (CK.cost_sum or 0) + ms, (CK.cost_n or 0) + 1          -- (the soak's average: 1 ms clock)
    local ph = phase0:match("^%d") or "?"
    CK.cost_ph = CK.cost_ph or {}
    local c = CK.cost_ph[ph] or { 0, 0 }
    c[1], c[2] = c[1] + ms, c[2] + 1
    CK.cost_ph[ph] = c
    if ms > (CK.worst_soak or 0) then CK.worst_soak = ms end
    if ms > 10 then CK.over10 = (CK.over10 or 0) + 1 end
end

function coop8_check_step_worst_ms() return CK.worst_ms end

re.on_frame(function()
    if coop8_check_gen ~= GEN then return end
    if coop8_in_play ~= nil and not coop8_in_play() then CK.walk, CK.addr_key = nil, {} return end
    if coop8_mercs_here and coop8_mercs_here() then CK.walk = nil return end         -- (nothing saved there to compare)
    if coop8_check_mode() == "off" then CK.walk = nil pcall(flush) return end
    local now = os.clock()
    if CK.fix_due then
        local t0 = now
        local ok, err = pcall(coop8_check_fix_pass, now)
        if not ok then CK.errors = CK.errors + 1 log("fix pass error: " .. tostring(err)) end
        local ms = (os.clock() - t0) * 1000
        CK.worst_by = CK.worst_by or {}
        if ms > (CK.worst_by["fix"] or 0) then CK.worst_by["fix"] = ms end
        CK.cost_ph = CK.cost_ph or {}
        local c = CK.cost_ph["f"] or { 0, 0 }
        c[1], c[2] = c[1] + ms, c[2] + 1
        CK.cost_ph["f"] = c
        if ms > 10 then CK.over10 = (CK.over10 or 0) + 1 end
        pcall(flush)
        return
    end
    local ok, err = pcall(census_step, now)
    if not ok then CK.walk = nil log("census error: " .. tostring(err)) end
    pcall(flush)
end)

log("loaded (generation " .. GEN .. ")")
