-- coop8_hostworld.lua: village-coop, the guest loads the host's world (2026-12-15, owner: "Yes, build it"; design in
-- docs/superpowers/specs/2026-12-15-host-world-design.md, the bot experiments in dev/re8_coop_map/other_mods.md).
--
-- A save in RE8 is a list of records (about 1000: every door, crate and enemy, the story, the quests, the bag...). The
-- host's game writes that list into an object of ours, in memory (the game's own SaveMarkerHolder.PrepareSave, no file).
-- It goes to the guest as text. The guest then loads any save of its own, and just before the game applies it
-- (SaveLoadManager.PreApplySaveData) its records are changed for the host's: the game builds the host's world by itself.
--   * the guest keeps its own bag, Lei, item box, files, recipes, tutorials and play records, as they are at that moment
--     (KEEP), and its health, weapon and upgrades (MINE); unless the host plays somebody with another bag (Chris);
--   * with its own bag go its own pick-ups (2026-12-23): a supply, weapon or treasure only the host has taken still lies
--     there for the guest, one the guest has taken is gone (coop8_hostworld_item). Key items are the host's;
--   * while in the host's world (W.borrowed) no save slot of the guest is written: an autosave runs as usual but its last
--     step, SaveLoadManager.SaveViaStart, is skipped for a game slot, and the typewriter doesn't open. The system save
--     (options, challenges, unlocks: no world in it) goes on. It ends when the guest loads a save of its own (read from
--     the disk: bots, 2026-12-15), starts a new game or is back at the main menu; it lasts through a reset of the scripts
--     (coop8_hostworld.txt);
--   * the game's Restart there (after dying for real, or the pause menu's) gives the host's world again: the newest copy
--     here, asked for every REFRESH_EVERY s and when the guest goes down.
-- The text: "coop8world <format> <records> <lines>", then one line per value (see put). The way there: an event "worldask
-- <stamp> <format>" to the host; it answers "worldno <stamp> <why>", or hands the text to CoopNet (coopnet_world_out.txt),
-- whose own lane brings it into the guest's coopnet_world_in.txt; coopnet_world_state.txt says how far it is.
-- SAFETY: the text comes from another PC. It is read into records of ours first, and refused whole at the first thing that
-- doesn't add up: every type must fit the field it goes into, only game data records (app.*) are ever made, never an
-- engine object or a component, every value has its type's size. Only then is the loaded list touched.

local GEN = (coop8_hostworld_gen or 0) + 1
coop8_hostworld_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_hostworld] " .. tostring(msg)) end end

local FORMAT = 1
local MAX_LINES, MAX_DEPTH, MAX_STRING = 300000, 100, 20000        -- (a world has 30000 to 45000 lines)
local WRITE_MS = 3.0            -- the host writes its world this long a frame (about 100 ms in all)
local ASK_AGAIN, NO_ANSWER = 5, 15        -- s
local STUCK, TOO_LONG = 20, 90            -- s without a new part / for one world altogether
local BUSY_WAIT, LOADING_WAIT = 60, 180   -- s a host in a scene / still loading is waited for
local ARM_FOR, RETRY_FOR = 120, 180       -- s a load we asked for / a Restart's load may take to come
local MAX_TRIES = 3                       -- a world that came damaged or got stuck is asked for this often again
local REFRESH_EVERY = 300                 -- s between new copies while in the host's world
local STATE_FILE = "coop8_hostworld.txt"

local OLD = coop8_hostworld
coop8_hostworld = { borrowed = OLD and OLD.borrowed or false, text = OLD and OLD.text or nil, mine = OLD and OLD.mine or nil,
    host = OLD and OLD.host or nil, answered = OLD and OLD.answered or {}, n = OLD and OLD.n or 0, swaps = OLD and OLD.swaps or 0,
    blocked = OLD and OLD.blocked or 0, text_host = OLD and OLD.text_host or nil }
local W = coop8_hostworld
-- what the file says: in the host's world? (W.borrowed) And did we come in without a save of our own? (W.nosave, 2026-12-16: it
-- has to outlive "Reset scripts"; gone with the first save, or on leaving the host's world)
function coop8_hostworld_state(text)
    local on = (text or ""):find("^in the host's world") ~= nil
    return on, on and text:find("\nno save under it", 1, true) ~= nil
end
if OLD then W.nosave = OLD.nosave else W.borrowed, W.nosave = coop8_hostworld_state(safe(fs.read, STATE_FILE)) end

-- Records to text and back ------------------------------------------------------------------------------------------
-- One line per value: N nothing | O<type>, then its fields in order | S<hex> a string | L<type> <n> a list, A<type> <n> an
-- array, then their values | V<type> <hex> a value's bytes | P<number or true / false> | R<n> the nth object again | X a
-- link into the scene (never followed: nothing) | = a record starts. A value field is its bytes in hex, alone.
local info = {}
local PROPS = { ["via.behaviortree.NodeIDRef"] = { "ID" }, ["via.wwise.WwiseSavableSetStateParam"] = { "StateGroupId", "StateId" } }
local PRIM = { ["System.Int32"] = 4, ["System.UInt32"] = 4, ["System.Int16"] = 2, ["System.UInt16"] = 2, ["System.Byte"] = 1, ["System.SByte"] = 1,
    ["System.Int64"] = 8, ["System.UInt64"] = 8, ["System.Boolean"] = 1, ["System.Single"] = 4, ["System.Double"] = 8 }
local NOT_DATA = { ["via.Component"] = true, ["System.Delegate"] = true, ["System.MulticastDelegate"] = true, ["System.Type"] = true }
local function is_data(td)                  -- a plain game record: app.*, no component, no delegate
    if not td:get_full_name():find("^app%.") then return false end
    local t = td
    while t do if NOT_DATA[t:get_full_name()] then return false end t = t:get_parent_type() end
    return true
end
local function only_values(td, seen)        -- a struct with no object in it: its bytes can be copied
    seen = seen or {}
    local n = td:get_full_name()
    if seen[n] or PRIM[n] then return true end
    seen[n] = true
    for _, f in ipairs(td:get_fields()) do
        if not f:is_static() then
            local ft = f:get_type()
            if not ft:is_value_type() or not only_values(ft, seen) then return false end
        end
    end
    return true
end
local function tinfo(td)
    local n = td:get_full_name()
    local i = info[n]
    if i then return i end
    i = { name = n, td = td, f = {} }
    local el = n:match("^System%.Collections%.Generic%.List`1<(.+)>$")
    if el then i.kind = "L"
    else el = n:match("^(.+)%[%]$") if el then i.kind = "A" end end
    if el then
        i.el = sdk.find_type_definition(el)
        info[n] = i
        return i
    end
    if n == "System.String" then i.kind = "S" info[n] = i return i end
    i.kind = "O"
    local t = td
    while t do
        local tn = t:get_full_name()
        if tn == "System.Object" or tn == "System.ValueType" or tn == "via.Object" then break end
        for _, f in ipairs(t:get_fields()) do
            if not f:is_static() then
                local ft = f:get_type()
                local ftn = ft:get_full_name()
                local r = { name = f:get_name(), td = ft, off = f:get_offset_from_base() }
                if ft:is_value_type() then
                    r.k, r.size = "V", ft:get_valuetype_size()
                    if not only_values(ft) then r.k = "X" end
                elseif PROPS[ftn] or ftn == "System.String" or ftn:find("^System%.Collections%.Generic%.List`1<") or ftn:find("%[%]$") or is_data(ft) then r.k = "P"
                else r.k = "X" end                -- (via.GameObject, behaviour trees, delegates)
                i.f[#i.f + 1] = r
            end
        end
        t = t:get_parent_type()
    end
    info[n] = i
    return i
end

local HEX = {}
for k = 0, 255 do HEX[k] = string.format("%02x", k) end
local function read_bytes(o, off, size)
    local s = {}
    for k = 0, size - 1 do s[k + 1] = HEX[o:read_byte(off + k) & 0xFF] end
    return table.concat(s)
end
local function write_bytes(o, off, hex)
    for k = 0, #hex // 2 - 1 do o:write_byte(off + k, tonumber(hex:sub(k * 2 + 1, k * 2 + 2), 16)) end
end

local function put(S, v)
    local out = S.out
    if v == nil then out[#out + 1] = "N" return end
    -- (a string in a list or an array comes as an object: taken as its text)
    if type(v) == "userdata" and v:get_type_definition():get_full_name() == "System.String" then v = v:call("ToString") end
    if type(v) == "string" then out[#out + 1] = "S" .. (v:gsub(".", function(c) return HEX[c:byte()] end)) return end
    if type(v) ~= "userdata" then out[#out + 1] = "P" .. (math.type(v) == "float" and string.format("%.17g", v) or tostring(v)) return end
    local td = v:get_type_definition()
    local i = tinfo(td)
    if PRIM[i.name] then
        local x = v:get_field("mValue")
        if x == nil then x = v:get_field("m_value") end
        out[#out + 1] = "P" .. tostring(x)
        return
    end
    if td:is_value_type() then out[#out + 1] = "V" .. i.name .. " " .. read_bytes(v, 0, td:get_valuetype_size()) return end
    if i.kind == "O" and not PROPS[i.name] and not is_data(td) then out[#out + 1] = "N" return end
    local a = v:get_address()
    if S.seen[a] then out[#out + 1] = "R" .. S.seen[a] return end
    S.n = S.n + 1
    S.seen[a] = S.n
    S.keep[S.n] = v
    if i.kind == "L" then
        local n = v:call("get_Count")
        out[#out + 1] = "L" .. i.name .. " " .. n
        for k = 0, n - 1 do put(S, v:call("get_Item", k)) end
    elseif i.kind == "A" then
        local e = coop8_elements(v)
        out[#out + 1] = "A" .. i.name .. " " .. #e
        for k = 1, #e do put(S, e[k]) end
    else
        out[#out + 1] = "O" .. i.name
        if PROPS[i.name] then for _, p in ipairs(PROPS[i.name]) do put(S, v:call("get_" .. p)) end return end
        for _, f in ipairs(i.f) do
            if f.k == "V" then out[#out + 1] = read_bytes(v, f.off, f.size)
            elseif f.k == "X" then out[#out + 1] = "X"
            else put(S, v:get_field(f.name)) end
        end
    end
end
-- secs (a table of records) -> lines, how many records couldn't be written. tick (optional) is called after each record.
function coop8_hostworld_write(secs, tick)
    local S = { out = {}, seen = {}, keep = {}, n = 0 }
    local bad = 0
    for _, s in ipairs(secs) do
        local mark, objs = #S.out, S.n
        S.out[mark + 1] = "="
        local ok, e = pcall(put, S, s)
        if not ok then
            bad = bad + 1
            log("a record couldn't be written: " .. tostring(e))
            for j = #S.out, mark + 1, -1 do S.out[j] = nil end
            for a, k in pairs(S.seen) do if k > objs then S.seen[a] = nil end end        -- (its objects' numbers go again)
            S.n = objs
        end
        if tick then tick() end
    end
    return S.out, bad
end

local function no(why) error({ why = why }, 0) end
-- may a plain number go where td is declared? A number or an enum: never a small struct (it would be taken for an address).
function coop8_hostworld_takes_number(td) return PRIM[td:get_full_name()] ~= nil or td:is_enum() == true end
local function make(td)
    local n = td:get_full_name()
    local o
    if n:find("`") then             -- (create_instance gives nothing for a generic type)
        local t = sdk.find_type_definition("System.Type"):get_method("GetType(System.String)"):call(nil, sdk.create_managed_string(n))
        o = t and sdk.find_type_definition("System.Activator"):get_method("CreateInstance(System.Type)"):call(nil, t)
    else o = td:create_instance() end
    if not o or o:get_type_definition():get_full_name() ~= n then no("can't make a " .. n) end
    return o:add_ref_permanent() or o
end
-- The next value, which goes into something declared as `want`.
local function get(R, want, depth)
    if depth > MAX_DEPTH then no("too deep") end
    local s = R.t[R.p]
    if type(s) ~= "string" or s == "" then no("it ends too early") end
    R.p = R.p + 1
    local c, rest = s:sub(1, 1), s:sub(2)
    local wn = want:get_full_name()
    if c == "P" then
        local size = coop8_hostworld_takes_number(want) and (PRIM[wn] or want:get_valuetype_size())
        if not size then no("a number where a " .. wn .. " goes") end
        if wn == "System.Boolean" then
            if rest ~= "true" and rest ~= "false" then no("not a yes or no") end
            return rest == "true"
        end
        local x = tonumber(rest)
        if not x then no("not a number") end
        if wn == "System.Single" or wn == "System.Double" then return x + 0.0 end     -- (a Lua integer arrives as garbage there)
        x = math.tointeger(x)
        if not x or (size < 8 and (x >= 1 << (size * 8) or x < -(1 << (size * 8 - 1)))) then no("a number too big") end
        return x
    end
    if c == "V" then
        local n, h = rest:match("^(%S+) (%x+)$")
        if n ~= wn or not want:is_value_type() or not only_values(want) or #h ~= want:get_valuetype_size() * 2 then no("a value that isn't a " .. wn) end
        local v = ValueType.new(want)
        write_bytes(v, 0, h)
        return v
    end
    if want:is_value_type() then no("no value where a " .. wn .. " goes") end
    if c == "N" and rest == "" then return nil end
    if c == "S" then
        if wn ~= "System.String" or #rest % 2 ~= 0 or #rest > MAX_STRING or rest:find("%X") then no("not a string") end
        local ms = sdk.create_managed_string((rest:gsub("%x%x", function(h) return string.char(tonumber(h, 16)) end)))
        return ms:add_ref_permanent() or ms
    end
    if c == "R" then
        local k = math.tointeger(tonumber(rest))
        local o, td = R.o[k or 0], R.td[k or 0]
        if not o or not (td:get_full_name() == wn or td:is_a(want)) then no("an object from nowhere") end
        return o
    end
    if c == "L" or c == "A" then
        local tn, n = rest:match("^(.+) (%d+)$")
        n = math.tointeger(tonumber(n))
        if tn ~= wn then no("a " .. tostring(tn):sub(1, 80) .. " where a " .. wn .. " goes") end
        if not n or n > #R.t - R.p + 1 then no("a list longer than the world") end
        local i = tinfo(want)
        if i.kind ~= c or not i.el then no("not a list: " .. wn) end
        local me, o = R.n + 1, nil
        R.n = me
        if c == "L" then
            o = make(want)
            R.o[me], R.td[me] = o, want
            for _ = 1, n do o:call("Add", get(R, i.el, depth + 1)) end
        else
            local rt = sdk.typeof(i.el:get_full_name())
            o = rt and sdk.find_type_definition("System.Array"):get_method("CreateInstance(System.Type, System.Int32)"):call(nil, rt, n)
            if not o then no("can't make a " .. wn) end
            o = o:add_ref_permanent() or o
            R.o[me], R.td[me] = o, want
            for k = 0, n - 1 do
                local v = get(R, i.el, depth + 1)
                if v ~= nil then o[k] = v end
            end
        end
        return o
    end
    if c ~= "O" then no("an unknown mark") end
    local td = sdk.find_type_definition(rest)
    if not td then no("an unknown type: " .. rest:sub(1, 80)) end
    if not (PROPS[rest] or is_data(td)) or td:is_value_type() then no("not a record: " .. rest:sub(1, 80)) end
    if not (rest == wn or td:is_a(want)) then no("a " .. rest:sub(1, 80) .. " where a " .. wn .. " goes") end
    local i = tinfo(td)
    local me, o = R.n + 1, make(td)
    R.n = me
    pcall(o.call, o, ".ctor()")
    R.o[me], R.td[me] = o, td
    if PROPS[rest] then
        for _, p in ipairs(PROPS[rest]) do
            local g = td:get_method("get_" .. p)
            o:call("set_" .. p, get(R, g:get_return_type(), depth + 1))
        end
        return o
    end
    for _, f in ipairs(i.f) do
        if f.k == "V" then
            local h = R.t[R.p]
            if type(h) ~= "string" or #h ~= f.size * 2 or h:find("%X") then no("a value of the wrong size in " .. rest:sub(1, 80)) end
            write_bytes(o, f.off, h)
            R.p = R.p + 1
        elseif f.k == "X" then
            if R.t[R.p] ~= "X" then no("a link into the scene") end
            R.p = R.p + 1
        else o:set_field(f.name, get(R, f.td, depth + 1)) end
    end
    return o
end
-- lines -> the records (a table), or nil and why not. Nothing of the game is touched.
function coop8_hostworld_read(lines)
    local base = sdk.find_type_definition("app.SaveDataSection_Base")
    local R = { t = lines, p = 1, o = {}, td = {}, n = 0 }
    local secs = {}
    local ok, e = pcall(function()
        if #lines == 0 then no("empty") end
        if #lines > MAX_LINES then no("too long") end
        while R.p <= #lines do
            if lines[R.p] ~= "=" then no("not a record at line " .. R.p) end
            R.p = R.p + 1
            local s = get(R, base, 1)
            if s == nil then no("an empty record") end
            secs[#secs + 1] = s
        end
    end)
    if ok then return secs end
    return nil, type(e) == "table" and e.why or tostring(e)
end

-- This game's world --------------------------------------------------------------------------------------------------
-- The managers whose records a save of the game's own adds first (without them: no story, quests or bag; bots 2026-12-15).
local MANAGERS = { "SaveLoadManager", "SceneTransitionManager", "LevelFlowManager", "PlayerInfoHolder", "ContentTimer", "InventoryManager",
    "ItemBoxManager", "TutorialManager", "ShopAssortmentManager", "FileManager", "MapManager", "QuestManager", "RecipeManager",
    "EnvSceneManager", "DeadBodyManager", "WwiseManagerApp", "GameEnvironmentStateManager", "ShopMessageManager",
    "EnvVillageSceneManager", "ObjectiveManager", "AsyncFolderControlManager", "ContentVariablesManager", "GameRecordManager",
    "DoorStateSetManager", "ItemSpawnInfoHolder", "FsmStateManager", "RankManager", "ActivateObjectActionManager",
    "EnvTerrainSceneManager", "UDSManagerApp" }
-- Shadows of Rose (2026-12-22) saves the same way, with five managers of its own besides.
local ROSE_MANAGERS = { "Ch10ContentVariablesManager", "Ch10GameRecordManager", "Ch10MapManager", "Ch10PlayerInfoHolder", "Ch10RankManager" }
local function in_rose() return coop8_rose_here ~= nil and coop8_rose_here() == true end        -- (not by the chapter: it reads empty for a frame now and then)
-- which story is that world's: Rose's has her own play record in it. Pure.
function coop8_hostworld_text_rose(text) return text ~= nil and text:find("app.Ch10GameRecordManager.SaveDataCh10", 1, true) ~= nil end
-- -> the records (a table), and the list they are in (clear it once done). On the game's own update only. About 2 ms.
function coop8_hostworld_snapshot()
    local h = sdk.get_managed_singleton("app.SaveMarkerHolder")
    local slot = sdk.create_instance("app.SaveDataGameSlot")
    slot = slot:add_ref_permanent() or slot
    slot:call(".ctor()")
    local arr = sdk.create_managed_array("System.Object", 1)      -- PrepareSave takes a reference to a slot: this one's element
    arr = arr:add_ref_permanent() or arr
    arr[0] = slot
    local off
    for o = 0x10, 0x40, 8 do if arr:read_qword(o) == slot:get_address() then off = o break end end
    if not off then error("no room for the slot", 0) end
    for _, n in ipairs(MANAGERS) do
        local s = sdk.get_managed_singleton("app." .. n)
        if s then h:call("RegisterSaveDataFromSingleton", s) end
    end
    for _, n in ipairs(in_rose() and ROSE_MANAGERS or {}) do
        local s = sdk.get_managed_singleton("app." .. n)
        if s then h:call("RegisterSaveDataFromSingleton", s) end
    end
    sdk.find_type_definition("app.SaveMarkerHolder"):get_method("PrepareSave"):call(h, sdk.to_ptr(arr:get_address() + off))
    local list = arr[0]:get_field("SaveList") or arr[0]:get_field("<SaveList>k__BackingField")
    local secs = {}
    for k = 0, list:call("get_Count") - 1 do secs[k + 1] = list:call("get_Item", k) end
    return secs, list
end
local function head(secs, lines) return string.format("coop8world %d %d %d", FORMAT, secs, lines) end

-- Decisions (pure, for the tests) -----------------------------------------------------------------------------------
-- The host: why its world can't be taken now, or nil.
function coop8_hostworld_refuse(c)
    if c.other then return "version" end
    if c.mode then return "mode" end
    if c.borrowed or c.role == "guest" or c.role == "joiner" then return "guest" end       -- (a party: only the host answers)
    if not c.play or not c.settled then return "loading" end
    if c.scene then return "scene" end
    return nil
end
-- The guest waiting for a world. q: stamp, t (first asked), since (this stamp), ask_t, n and moved_t (parts here, when the
-- last came), busy and busy_t (the host's no), busy_from (this reason since), tries (asked anew). st: CoopNet's "in" line. -> "ask", "take", "retry" (ask anew) or "give up"
-- and why; nil: wait.
function coop8_hostworld_wait(q, st, now)
    local here = st.id == q.stamp
    if here and st.state == "ready" then return "take" end
    if now < q.t then return "ask" end
    if q.busy then
        if q.busy ~= "scene" and q.busy ~= "loading" then return "give up", q.busy end
        local long = now - (q.busy_from or q.t) > (q.busy == "loading" and LOADING_WAIT or BUSY_WAIT)
        if long or now - q.t > LOADING_WAIT + BUSY_WAIT then return "give up", q.busy end
        return now - q.busy_t >= ASK_AGAIN and "retry" or nil
    end
    if now - (q.since or q.t) > TOO_LONG then return "give up", "too slow" end
    local stuck = here and q.moved_t and now - q.moved_t > STUCK
    if here and st.state == "bad" or stuck then
        if (q.tries or 0) >= MAX_TRIES then return "give up", stuck and "too slow" or "unreadable" end
        return "retry"
    end
    if here then return nil end
    if now - (q.since or q.t) >= NO_ANSWER then return "give up", "no answer" end
    if not q.ask_t or now - q.ask_t >= ASK_AGAIN then return "ask" end
    return nil
end
-- A load is about to be applied: "swap" (the host's world) or "own".
-- (bare: a load without a save was asked for; count: the records read from a save. With any, it is a save the player loads after all.)
function coop8_hostworld_at_load(s, now)
    if not s.world then return "own" end
    local restart = s.borrowed and s.retry_t and now >= s.retry_t and now - s.retry_t < RETRY_FOR
    -- (a load without a save that never came, then a Restart in the host's world: the host's again - audit 2026-12-18)
    -- (fresh: a Restart in the host's new game - whatever the list still holds, it isn't a save the player picked)
    if s.bare then return (s.count == 0 or restart or s.fresh) and "swap" or "own" end
    if s.arm_t and now >= s.arm_t and now - s.arm_t < ARM_FOR then return "swap" end
    if restart then return "swap" end
    return "own"
end
-- The game makes a New Game+ of a save made after the credits, whatever else is in it: it goes by that slot's own mark. Not
-- when this load brings the host's world (a guest who had finished the game got the difficulty screen instead; bots, 2026-12-16).
function coop8_hostworld_no_lap(s, now) return s.landing == true or coop8_hostworld_at_load(s, now) == "swap" end
-- Whose bag: the guest's own, unless the host plays somebody with another one (InventoryManager's activeInventoryHash).
function coop8_hostworld_whose_bag(mine, hosts) return mine ~= nil and mine == hosts and "mine" or "host" end

-- The host ------------------------------------------------------------------------------------------------------------
local WHY = { version = "you two have different versions of the mod", guest = "they aren't the host",
    loading = "their game is loading", scene = "they're in a cutscene", ["no answer"] = "no answer from their game",
    ["too slow"] = "the connection is too slow", story = "they're playing another story", mode = "they're playing The Mercenaries" }
-- The Mercenaries has no world to give. (Shadows of Rose has: coop8_hostworld_text_rose keeps the two stories apart.)
local function other_mode()
    local m = sdk.find_type_definition("app.UtilApp"):get_method("isMersenariesMode")
    return m ~= nil and safe(m.call, m, nil) == true
end
local function host_name() return W.host or "the host" end
-- (parties of up to 4, 2026-12-22: each guest's ask in its turn, one waiting for each of them - k, their slot -, its newest)
if coop8_ev_words then coop8_ev_words(coop8_ev_host, "worldask") end
local function ask_key(stamp, k) return (k or 1) > 1 and k .. ":" .. stamp or stamp end
local function on_ask(stamp, format, k)
    if W.answered[ask_key(stamp, k)] then return end     -- (the ghost hands out again, in play, what came during a load)
    k = k or 1
    local q = { stamp = stamp, other = format ~= tostring(FORMAT), k = k }
    if not W.want or W.want.own or (W.want.k or 1) == k then W.want = q return end
    W.more = W.more or {}
    for i, o in ipairs(W.more) do if o.k == k then W.more[i] = q return end end
    W.more[#W.more + 1] = q
end
function coop8_hostworld_asks() return W end           -- (for the tests)
-- (at the menu nobody has read who is here yet: friends 2 and 3 are addressed as they asked)
local function tell(k, text)
    coop8_send_event((k or 1) > 1 and "@>" .. k .. " " .. text or coop8_to and coop8_to(k, text) or text, true)
end
local function begin(stamp, now, k)
    local secs, list = coop8_hostworld_snapshot()
    local job = { stamp = stamp, list = list, t = now, secs = #secs, k = k }
    job.co = coroutine.create(function()
        local lines, bad = coop8_hostworld_write(secs, function() if os.clock() > job.until_t then coroutine.yield() end end)
        job.lines, job.bad = #lines, bad
        job.text = head(#secs, #lines) .. "\n" .. table.concat(lines, "\n")
    end)
    W.job = job
end
local function host_step(now)
    local J = W.job
    if J then
        local function stop(why)                          -- (asked again by the guest a moment later)
            W.job = nil
            log("our world wasn't finished: " .. why)
            if J.stamp then tell(J.k, "worldno " .. J.stamp .. " loading") end
        end
        if not (coop8_in_play and coop8_in_play()) then return stop("no longer in play") end
        J.until_t = os.clock() + WRITE_MS / 1000
        local ok, e = coroutine.resume(J.co)
        if not ok then return stop("it couldn't be written: " .. tostring(e)) end
        if coroutine.status(J.co) ~= "dead" then return end
        pcall(J.list.call, J.list, "Clear")
        if J.bad > 0 then return stop(J.bad .. " records couldn't be written") end      -- (never a world with holes)
        W.job = nil
        if not J.stamp then                              -- (a guest on its own in the host's world: our own copy, for a Restart)
            W.text, W.text_t, W.capture, W.text_host = J.text, now, true, coop8_coopsave and coop8_coopsave.host or nil
            log(string.format("our own copy of this world: %d records", J.secs))
            return
        end
        -- (a file of its own for each friend: CoopNet sends it to that one)
        fs.write((J.k or 1) > 1 and "coopnet_world_out" .. J.k .. ".txt" or "coopnet_world_out.txt", "world " .. J.stamp .. "\n" .. J.text .. "\nend " .. J.stamp .. "\n")
        log(string.format("our world is on its way to the friend: %d records, %d lines, %.1f s", J.secs, J.lines, now - J.t))
        return
    end
    if not W.want and W.more and W.more[1] then W.want = table.remove(W.more, 1) end
    local q = W.want
    if not q then return end
    W.want = nil
    if q.own then begin(nil, now) return end
    W.answered[ask_key(q.stamp, q.k)] = true
    local why = coop8_hostworld_refuse({ other = q.other, borrowed = W.borrowed, role = coop8_join_role and coop8_join_role(), mode = other_mode(), play = coop8_in_play and coop8_in_play() == true,
        settled = coop8_settled == nil or coop8_settled(now) == true, scene = coop8_cutscene_running and coop8_cutscene_running(now) or false })
    if why then
        log("the friend asked for our world: not now (" .. why .. ")")
        tell(q.k, "worldno " .. q.stamp .. " " .. why)
        return
    end
    begin(q.stamp, now, q.k)
end

-- The guest -----------------------------------------------------------------------------------------------------------
local function say(text) if coop8_join_say then coop8_join_say(text, true) end log(text) end
local function write_state() safe(fs.write, STATE_FILE, W.borrowed and "in the host's world\n" .. (W.nosave and "no save under it\n" or "") or "in our own world\n") end
local function set_borrowed(on, why, no_things)             -- no_things: ours aren't in it, so our co-op save isn't its (no checkpoint over it)
    if W.borrowed ~= on then log((on and "in the host's world: our saves stay as they are (" or "our own world again: saving as usual (") .. why .. ")") end
    W.borrowed = on
    if not on then W.nosave = false end
    write_state()
    if on and coop8_coopsave_enter then coop8_coopsave_enter(W.text_host, nil, false,
        no_things or coop8_coopsave_fresh_with ~= nil and coop8_coopsave_fresh_with(W.text_host)) end
end
function coop8_hostworld_borrowed_now(why) set_borrowed(true, why) end      -- (for the tests)
function coop8_hostworld_has_save()                     -- (coop8_coopsave.lua: there is a save now)
    if W.nosave then W.nosave = false write_state() log("we have a save now") end
end
-- No world of the host's went in: which save is it? (coop8_coopsave.lua: a co-op save or one of our own)
local function own_loaded()
    local slot = safe(function() return sdk.get_managed_singleton("app.SaveLoadManager"):get_field("<slotIndex>k__BackingField") end)
    log("slot " .. tostring(slot) .. " loaded")
    if coop8_coopsave_loaded then coop8_coopsave_loaded(slot) end
end
local function new_stamp()
    W.n = W.n + 1
    return (os.time() % 4000000) * 1000 + W.n % 1000
end
local function send_ask(q, now)
    q.ask_t = now
    if coop8_send_event then coop8_send_event("worldask " .. q.stamp .. " " .. FORMAT, true) end
end
-- Ask the host for its world. done(ok, why) is called once. why_asked: for the log.
-- story: "rose" / "main", the one to be started with it (nil: the one we're in, in play): a world of the other isn't taken.
function coop8_hostworld_ask(why_asked, host, done, story)
    if coop8_hostworld_gen ~= GEN then return false end
    W.host = host or W.host
    if W.q then W.q.done, W.q.story = done or W.q.done, story or W.q.story return true end        -- (one on its way: its answer is for the newest asker)
    W.q = { stamp = new_stamp(), t = os.clock(), done = done, story = story }
    log("asking for the host's world: " .. why_asked)
    return true
end
function coop8_hostworld_cancel(why) if W.q then W.q = nil log("no longer waiting for the host's world: " .. why) end end
-- how much of the world is here (%), and why the host can't send it yet
function coop8_hostworld_progress()
    local q = W.q
    return q and q.n and q.of and q.of > 0 and math.floor(100 * q.n / q.of) or nil, q and q.busy
end
local function in_state()
    local id, state, n, of = ("\n" .. (fs.read("coopnet_world_state.txt") or "")):match("\nin (%d+) (%a+) (%d+)/(%d+)")
    return { id = tonumber(id), state = state, n = tonumber(n), of = tonumber(of) }
end
-- What came in, for the world with this stamp: its text and how many records it says it has, or nil. (No smallest size: in
-- Chapter 1 a world has 74 records; a world without what it can't do without is refused at the load, coop8_hostworld_missing.)
function coop8_hostworld_parcel(all, stamp)
    local first, last = "world " .. tostring(stamp) .. "\n", "\nend " .. tostring(stamp) .. "\n"
    if all:sub(1, #first) ~= first or all:sub(-#last) ~= last then return nil end
    local body = all:sub(#first + 1, -#last - 1)
    local format, secs = body:match("^coop8world (%d+) (%d+) %d+\n")
    secs = math.tointeger(tonumber(secs))
    if tonumber(format) ~= FORMAT or not secs or secs < 1 then return nil end
    return body, secs
end
function coop8_hostworld_story_ok(want, play, rose, world_rose)        -- (pure)
    if want then return world_rose == (want == "rose") end
    return not play or rose == world_rose
end
local function take(q)
    local body, secs = coop8_hostworld_parcel(((fs.read("coopnet_world_in.txt") or ""):gsub("\r", "")), q.stamp)
    if not body then return false end
    -- (the host went on to another story: a Restart here must not load that one, the game can't change stories in play)
    -- (nor at the menus: a host who backed out of one story and started the other answered with the other's; review 2026-12-22)
    if not coop8_hostworld_story_ok(q.story, coop8_in_play and coop8_in_play() == true, in_rose(), coop8_hostworld_text_rose(body)) then return false, "story" end
    W.text, W.text_t, W.text_host = body, os.clock(), coop8_coopsave_host and coop8_coopsave_host() or nil
    log("the host's world is here: " .. secs .. " records, " .. #body .. " characters")
    return true
end
local function ask_step(now)
    local q = W.q
    if not q or (W.look_t and now - W.look_t < 0.2 and now >= W.look_t) then return end
    W.look_t = now
    local st = in_state()
    if st.id == q.stamp and st.n ~= q.n then q.n, q.of, q.moved_t = st.n, st.of, now end
    local act, why = coop8_hostworld_wait(q, st, now)
    if act == "ask" then
        if now < q.t then q.t, q.since = now, nil end
        send_ask(q, now)
    elseif act == "retry" then
        if not q.busy then q.tries = (q.tries or 0) + 1 end
        q.stamp, q.since, q.n, q.of, q.moved_t, q.busy = new_stamp(), now, nil, nil, nil, nil
        send_ask(q, now)
    elseif act == "take" or act == "give up" then
        local ok = act == "take"
        if ok then ok, why = take(q) end
        W.q = nil
        if ok and q.refresh then W.capture = true end       -- (our things of the same moment as the world)
        if not ok then log("no world from the host: " .. tostring(why or "not readable")) end
        if q.done then
            local okd, e = pcall(q.done, ok, WHY[why or ""] or "it couldn't be read")
            if not okd then log("error after asking: " .. tostring(e)) end
        end
    end
end
function coop8_hostworld_on_event(text, from)
    if coop8_hostworld_gen ~= GEN then return end
    -- (friends 2 and 3: a guest's ask to the host, nothing else. Asked of everybody, another guest at the menu said no for the host)
    if (from or 1) > 1 and not (text:find("^worldask ") and coop8_is_host_now()) then return end
    local stamp, format = text:match("^worldask (%d+) (%d+)$")
    if stamp then on_ask(stamp, format, from) return end
    local no_stamp, why = text:match("^worldno (%d+) (%a+)$")
    local q = W.q
    if no_stamp and q and tostring(q.stamp) == no_stamp then
        if q.busy_why ~= why then q.busy_why, q.busy_from = why, os.clock() end
        q.busy, q.busy_t = why, os.clock()
        log("the host's world can't be had now: " .. why)
    end
end
coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text, from)
    if coop8_hostworld_gen == GEN and text:sub(1, 5) == "world" then coop8_hostworld_on_event(text, from) end
end

-- The swap -----------------------------------------------------------------------------------------------------------
local KEEP = {}         -- records the guest keeps whole; bag: the host's when they play somebody else
for n, bag in pairs({ ["InventoryManager.SaveData"] = true, ["ItemBoxManager.SaveData"] = true, ["GameRecordManager.SaveData"] = false,
    ["TutorialManager.SaveData"] = false, ["FileManager.SaveData"] = false, ["RecipeManager.SaveData"] = false, ["SaveDataSection_SaveLoad"] = false }) do
    KEEP["app." .. n] = { bag = bag }
end
local INVENTORY, PLAYER = "app.InventoryManager.SaveData", "app.PlayerInfo_SaveSection"
-- in the player's own record: the host's place, the guest's health, weapon and upgrades
local ROSE_PLAYER, MINE_ROSE = "app.Ch10PlayerInfoHolder.Ch10PlayerInfo_SaveSection", { "SaveCurrentESPEnergy", "SaveESPPowerUPItemNum" }      -- (Rose: her flasks' upgrades)
local MINE = { "SaveEquipWpRight", "SaveHealth", "SaveEquipWpRightPl2000", "SaveHealthPl2000", "SaveHealth1Custom", "SaveHealth2Custom",
    "SaveHealth3Custom", "SaveGuard1Custom", "SaveGuard2Custom", "SaveAgility1Custom" }
local ITEM = "app.Spawn.SaveDataSection_ItemSpawnInfo"        -- one item lying in the world: taken or not
-- Whose record of it goes in: own = each player's own kind (coop8_items_mine); mine, hosts = picked up in that world (nil: no
-- record, never there). -> "host", "mine", or "new" (none: it lies there as in a new game). Pure.
function coop8_hostworld_item(own, mine, hosts)
    if not own or mine == hosts then return "host" end
    if mine == nil then return hosts and "new" or "host" end
    return "mine"
end
local function item_key(s) return tostring(s:get_field("SaveGuid"):call("ToString()")) end
local LOW_HEALTH = 500.0         -- not given back with less (the copy made as we went down has none)
local function name(o) return o:get_type_definition():get_full_name() end
local function lines_of(text)
    local t = {}
    for l in (text .. "\n"):gmatch("([^\n]*)\n") do t[#t + 1] = l end
    return t
end
-- our own records as they are now, as text (on the game's update)
local function capture_mine()
    local secs, list = coop8_hostworld_snapshot()
    local out = {}
    for _, s in ipairs(secs) do
        local n = name(s)
        if KEEP[n] or n == PLAYER or n == ROSE_PLAYER or n == ITEM then out[#out + 1] = s end
    end
    W.mine = table.concat((coop8_hostworld_write(out)), "\n")
    pcall(list.call, list, "Clear")
end
-- Records a world can't do without: the chapter, the story and the host's place. names: { [type name] = record }
function coop8_hostworld_missing(names)
    for _, n in ipairs({ "app.SceneTransitionManager.SaveDataClass", "app.LevelFlowManager.SaveDataClass", PLAYER }) do
        if not names[n] then return n end
    end
    return nil
end
-- The loaded list filled anew, or as it was: -> true, or false and whether it is neither now.
function coop8_hostworld_refill(list, new)
    local old = {}
    for k = 0, list:call("get_Count") - 1 do
        local s = list:call("get_Item", k)
        old[k + 1] = type(s) == "userdata" and s:add_ref() or s
    end
    local function fill(with)
        return pcall(function()
            list:call("Clear")
            for _, s in ipairs(with) do list:call("Add", s) end
        end)
    end
    if fill(new) then return true end
    return false, not fill(old)
end
-- the host's world that is here, built: its records and { [type name] = record }; or nil and why it can't be used
local function build()
    if not W.text then return nil, "no world here" end
    local secs, why = coop8_hostworld_read(lines_of(W.text:sub((W.text:find("\n", 1, true) or 0) + 1)))
    if not secs then return nil, why end
    if #secs ~= tonumber(W.text:match("^coop8world %d+ (%d+)")) then return nil, "records missing" end
    local names = {}
    for _, s in ipairs(secs) do names[name(s)] = s end
    local gap = coop8_hostworld_missing(names)
    if gap then return nil, "without " .. gap end
    return secs, names
end
-- Can it be used? (On the game's update. A guest with no save has nothing to fall back on: asked before its load begins.)
function coop8_hostworld_check()
    local ok, secs, why = pcall(build)
    if ok and secs then return true end
    return false, tostring(ok and why or secs)
end
-- A guest with no save (2026-12-16): the host's play statistics, challenges and seen tutorials aren't theirs. Emptied in
-- place, as a new game starts (a record made by us isn't taken by the game: the old one stays); the difficulty is the host's.
local EMPTY = { ["app.GameRecordManager.SaveData"] = { "ItemUnits", "EnemyUnits", "DependDLCUnits", "UnlockWorks" }, ["app.TutorialManager.SaveData"] = { "datas" } }
function coop8_hostworld_fresh(s)
    local function clear(o, f) local l = o:get_field(f) if l then l:call("Clear") end end        -- (a list can be missing)
    for _, f in ipairs(EMPTY[name(s)] or {}) do clear(s, f) end
    local unit = name(s) == "app.GameRecordManager.SaveData" and s:get_field("PlayUnit")
    if not unit then return end
    for _, f in ipairs({ "CountOfDead", "UsedMoney", "CountOfGameClears", "CountOfCompound" }) do unit:set_field(f, 0) end
    clear(unit, "FastClearTimes")
end
-- last: a guest with no save, and it failed once: the host's world alone, record by record. (The game can't get out of a load
-- with nothing in it: its loading screen runs for good, whatever jump is asked for; bot A, 2026-12-16.)
local function swap(last)
    local t0 = os.clock()
    local list = sdk.get_managed_singleton("app.SaveLoadManager"):get_field("SaveDataGameSlot"):get_field("SaveList")
    local secs, hosts = build()
    if not secs then error(hosts, 0) end
    local own, why
    if last then own = {}                                -- (what is in the list now isn't ours)
    elseif W.mine then
        own, why = coop8_hostworld_read(lines_of(W.mine))
        if not own then log("our own things can't be read (" .. tostring(why) .. "): taken from the save") end
    end
    if not own then
        own = {}
        for k = 0, list:call("get_Count") - 1 do own[#own + 1] = list:call("get_Item", k):add_ref() end
    end
    local mine = {}
    for _, s in ipairs(own) do local n = name(s) if KEEP[n] or n == PLAYER or n == ROSE_PLAYER then mine[n] = s end end
    if #own == 0 then
        for _, s in ipairs(secs) do                      -- (the host's statistics are better than no world)
            local ok, e = pcall(coop8_hostworld_fresh, s)
            if not ok then log(name(s) .. " stays the host's: " .. tostring(e)) end
        end
    end
    local whose = coop8_hostworld_whose_bag(mine[INVENTORY] and mine[INVENTORY]:get_field("activeInventoryHash"),
        hosts[INVENTORY] and hosts[INVENTORY]:get_field("activeInventoryHash"))
    local new, kept = {}, 0
    local met = {}
    local taken, theirs = nil, 0                         -- our own pick-ups, with our own bag only
    if whose == "mine" and coop8_items_mine then
        taken = {}
        for _, s in ipairs(own) do if name(s) == ITEM then local k = safe(item_key, s) if k then taken[k] = s end end end
    end
    for _, s in ipairs(secs) do
        local n = name(s)
        if taken and n == ITEM then
            local k = safe(item_key, s)
            local m = k and taken[k]
            if k then met[k] = true end
            local use = k and coop8_hostworld_item(safe(coop8_items_mine, s:get_field("ItemIDHash")) == true, m and m:get_field("IsCompleted"),
                s:get_field("IsCompleted")) or "host"
            if use ~= "host" then theirs = theirs + 1 end
            if use == "mine" then s = m elseif use == "new" then s = nil end
        end
        if s then
        local k = KEEP[n]
        if k and mine[n] and (whose == "mine" or not k.bag) then s, kept = mine[n], kept + 1
        elseif n == PLAYER and mine[n] and whose == "mine" then
            for _, f in ipairs(MINE) do s:set_field(f, mine[n]:get_field(f)) end
        elseif n == ROSE_PLAYER and mine[n] and whose == "mine" then
            for _, f in ipairs(MINE_ROSE) do s:set_field(f, mine[n]:get_field(f)) end
        end
        if n == PLAYER then                            -- (a host who is down has none either)
            for _, f in ipairs({ "SaveHealth", "SaveHealthPl2000" }) do
                local hp = s:get_field(f)
                if type(hp) == "number" and hp < LOW_HEALTH then s:set_field(f, LOW_HEALTH) end
            end
        end
        new[#new + 1] = s
        end
    end
    for k, m in pairs(taken or {}) do                    -- (picked up where the host has never been: no record of theirs)
        if not met[k] and m:get_field("IsCompleted") == true and safe(coop8_items_mine, m:get_field("ItemIDHash")) == true then
            new[#new + 1], theirs = m, theirs + 1
        end
    end
    for n in pairs(KEEP) do if mine[n] and not hosts[n] then new[#new + 1], kept = mine[n], kept + 1 end end
    local was = list:call("get_Count")                    -- all of it is built: only now the loaded list is touched
    local ok, lost
    if last then
        list:call("Clear")
        local got = {}
        for _, s in ipairs(new) do if pcall(list.call, list, "Add", s) then got[name(s)] = true end end
        ok = coop8_hostworld_missing(got) == nil
    else ok, lost = coop8_hostworld_refill(list, new) end
    if not ok then error(lost and "lost" or "the loaded list didn't take it", 0) end
    W.swaps = W.swaps + 1
    log(string.format("the host's world goes in: %d records for our %d, %d kept (%s bag), %d items by our own pick-ups, %.0f ms", #new, was, kept,
        whose == "mine" and "our" or "the host's", theirs, (os.clock() - t0) * 1000))
end
-- A load of a save slot is about to be applied (its records are read, nothing is made of them yet).
local function on_load()
    local now = os.clock()
    -- (which playthrough of ours is it? before W.arm_t is spent: coop8_hostworld_brings)
    if coop8_kit_on_slot then
        local done, e = pcall(function() coop8_kit_on_slot(sdk.get_managed_singleton("app.SaveLoadManager"):get_field("<slotIndex>k__BackingField")) end)
        if not done then log("coop8_kit_on_slot: " .. tostring(e)) end
    end
    local count = W.bare and sdk.get_managed_singleton("app.SaveLoadManager"):get_field("SaveDataGameSlot"):get_field("SaveList"):call("get_Count")
    local bare = W.bare and count == 0
    local act = coop8_hostworld_at_load({ arm_t = W.arm_t, borrowed = W.borrowed, retry_t = W.retry_t, world = W.text ~= nil,
        bare = W.bare, count = count, fresh = W.fresh }, now)
    if W.bare and not bare and not W.fresh then W.mine = nil log("a save was loaded, not the host's world we asked for") end
    W.arm_t, W.retry_t, W.landing, W.bare, W.fresh = nil, nil, nil, nil, nil
    if act == "own" and not bare then set_borrowed(false, "a save of our own") own_loaded() return end
    local things = not bare or W.mine ~= nil
    local ok, e = pcall(swap)
    if not ok and bare then                              -- (no save of our own to fall back on)
        log("the host's world didn't go in, and we have no save: " .. tostring(e) .. "; once more, record by record")
        W.mine, things = nil, false
        ok, e = pcall(swap, true)
        if not ok then
            log("nor did that: " .. tostring(e))
            W.text_host = nil
            set_borrowed(true, "a load that went wrong")
            say("Couldn't load " .. host_name() .. "'s world. Close the game and join again.")
            return
        end
    end
    if ok then
        W.landing = { t = now }
        W.nosave = bare == true
        set_borrowed(true, "loaded", not things)
    else
        log("the host's world couldn't be used: " .. tostring(e))
        if e == "lost" then                              -- (neither world: nothing of it may be saved)
            W.text_host = nil                            -- (whose it is isn't known: no slot is written)
            set_borrowed(true, "a load that went wrong")
            say("This load went wrong: load your save again. Nothing is saved until then.")
            return
        end
        set_borrowed(false, "the host's world couldn't be used")
        own_loaded()
        if coop8_kit_on_jump then coop8_kit_on_jump("load") end        -- (our own save after all: our things as in any load)
        say("Couldn't load " .. host_name() .. "'s world: this is your " .. (coop8_coopsave and coop8_coopsave.coop and "co-op save" or "own save"))
    end
end
-- The next load is the host's world. keep_bag: our things as they are now (W.mine), else as in the save being loaded.
function coop8_hostworld_arm(keep_bag)
    if coop8_hostworld_gen ~= GEN or not W.text then return false end
    if not keep_bag then W.mine = nil end
    W.arm_t = os.clock()
    return true
end

function coop8_hostworld_disarm(why)                    -- the load we asked for didn't come
    W.bare, W.bare_start, W.fresh = nil, nil, nil W.load = nil
    if W.arm_t then W.arm_t = nil log("the next load is an ordinary one again: " .. why) end
end
-- coop8_kit.lua: the load that comes brings our things as they are now (the kit's record isn't put over them)
function coop8_hostworld_brings() return W.arm_t ~= nil and (W.mine ~= nil or W.bare == true) and os.clock() - W.arm_t < ARM_FOR end

-- Loading it in play: our things noted (on the game's update), our latest save read, then the jump, as Continue does it.
local HELPER = sdk.find_type_definition("app.SaveLoadHelper")
local function helper(n, ...) local m = HELPER:get_method(n) return m and m:call(nil, ...) end
-- s = { rose = we're in Rose's story, world_rose = the host's world is of her story, none = no save of ours, coop = a co-op save with
-- this host whose things we get } -> "read" (one of our saves first; of hers only the co-op save), "bare", or "menu": the game can't change stories in play (bots: the player stood in
-- an empty place of its own story), only from the main menu. Pure.
function coop8_hostworld_way(s)
    if (s.rose == true) ~= (s.world_rose == true) then return "menu" end
    if s.rose then return s.coop and "read" or "bare" end
    return s.none and "bare" or "read"
end
-- to the host's story by way of the main menu, as a guest who is Ready there (coop8_lobby.lua)
function coop8_hostworld_other_story(why) return why == WHY.story end
local function by_menu()
    if coop8_lobby_to_host and coop8_lobby_to_host() then return end
    say(host_name() .. " is playing another story. Quit to the main menu and join them from there.")
end
local function start_load()
    local way = coop8_hostworld_way({ rose = in_rose(), world_rose = coop8_hostworld_text_rose(W.text),
        none = coop8_coopsave_none ~= nil and coop8_coopsave_none() == true, coop = coop8_coopsave_things ~= nil and coop8_coopsave_things(W.text_host) ~= nil })
    if way == "menu" then by_menu() return end
    -- our things: as they are now, or our co-op save's with this host, if we come from our own game
    local keep = not coop8_coopsave_join or coop8_coopsave_join(W.text_host)
    if keep then capture_mine() end
    if way == "bare" then                 -- (a new game not saved yet: nothing to read)
        local function failed() say("Couldn't load " .. host_name() .. "'s world. Your game goes on as it is.") end
        if not coop8_hostworld_load_bare(nil, keep, function(ok) if not ok then failed() end end) then failed() end
        return
    end
    local tps = safe(function() return sdk.find_type_definition("app.UtilApp"):get_method("isTPSGameMode"):call(nil) end)
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    local grm = sdk.get_managed_singleton("app.GameRecordManager")
    local function view()                            -- (the load comes in the view these two say)
        if tps == nil then return end
        pcall(stm.call, stm, "set_isBootTPSModeFlg", tps)
        if grm then pcall(grm.call, grm, "setTPSMode", tps) end
    end
    view()
    helper("StartLoadAuto(System.Object)", nil)
    W.load = { t = os.clock(), view = view, keep = keep, rose = in_rose() }
end
-- Shadows of Rose from her own menu: our co-op save with this host first, for its things (its next checkpoint went over them with
-- the host's bag, review 2026-12-22); without one, or when it can't be read, the host's world alone. done(ok, why)
function coop8_hostworld_load_rose(done)
    if coop8_hostworld_gen ~= GEN or not W.text or W.load then return false end
    local slot = coop8_coopsave_things ~= nil and coop8_coopsave_things(W.text_host) or nil
    if not slot then return coop8_hostworld_load_bare(nil, false, done) end
    coop8_coopsave_load_next(slot)
    if not pcall(helper, "StartLoadAuto(System.Object)", nil) then return coop8_hostworld_load_bare(nil, false, done) end
    W.load = { t = os.clock(), view = function() end, keep = false, rose = true, done = done }
    return true
end
-- A guest with no save: the same jump without reading one first (bots 2026-12-16: the game takes it, from the main menu and
-- from the game over screen; in play ~12 s later). tps: the view (nil: as now); keep: our things as noted in W.mine;
-- done(ok, why): called from the game's next update, where the world is tried first.
function coop8_hostworld_load_bare(tps, keep, done)
    if coop8_hostworld_gen ~= GEN or not W.text or W.load then return false end
    if tps == nil then tps = safe(function() return sdk.find_type_definition("app.UtilApp"):get_method("isTPSGameMode"):call(nil) end) end
    W.bare_start = { tps = tps, keep = keep, done = done }
    return true
end
local function bare_start()
    local B = W.bare_start
    W.bare_start = nil
    local ok, why = coop8_hostworld_check()
    local rose = coop8_hostworld_text_rose(W.text)
    if ok and rose and not (coop8_rose_owned ~= nil and coop8_rose_owned() == true) then ok, why = false, "it needs the Winters' Expansion" end
    if ok then
        local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
        local grm = sdk.get_managed_singleton("app.GameRecordManager")
        if B.tps ~= nil and grm then pcall(grm.call, grm, "setTPSMode", B.tps) end
        if coop8_coopsave_load_next then coop8_coopsave_load_next(nil) end
        ok, why = coop8_hostworld_arm(B.keep), "not here"
        W.bare = ok or nil
        if ok and not pcall(stm.call, stm, rose and "requestLoadGameJumpCh10" or "requestLoadGameJump", false) then
            coop8_hostworld_disarm("the game didn't take it")
            ok, why = false, "the game didn't take it"
        end
        -- (the jump puts the view of the last game played here in this flag, whatever it said; bot A, 2026-12-16)
        if ok and B.tps ~= nil then pcall(stm.call, stm, "set_isBootTPSModeFlg", B.tps) end
    end
    log(ok and "loading the host's world with no save of our own" or "no load with no save of our own: " .. tostring(why))
    if B.done then B.done(ok, why) end
end
local function load_step(now)
    local L = W.load
    if not L or (now - L.t < 1.0 and now >= L.t) then return end
    local function bare()                             -- (her co-op save didn't read: the host's world all the same)
        say("Couldn't read your co-op save: you get " .. host_name() .. "'s items")
        if not coop8_hostworld_load_bare(nil, false, L.done) and L.done then L.done(false, "not taken") end
    end
    if safe(helper, "IsNowLoad") == true then
        if now - L.t > 30 then
            W.load = nil
            if L.rose then bare() else say("Couldn't read your save") end
        end
        return
    end
    W.load = nil
    local slot = sdk.get_managed_singleton("app.SaveLoadManager"):get_field("SaveDataGameSlot")
    local list = slot and slot:get_field("SaveList")
    if L.rose and (not list or list:call("get_Count") == 0) then bare() return end
    if not list or list:call("get_Count") == 0 then say("You need a save of your own first (an autosave is enough)") return end
    L.view()
    if not coop8_hostworld_arm(L.keep) then return end
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    if pcall(stm.call, stm, L.rose and "requestLoadGameJumpCh10" or "requestLoadGameJump", false) then
        if L.done then L.done(true) end
    else
        coop8_hostworld_disarm("the game didn't take it")
        if L.done then return L.done(false, "the game didn't take it") end
        say("Couldn't load " .. host_name() .. "'s world. Your game goes on as it is.")
    end
end
function coop8_hostworld_can_ask()
    if coop8_hostworld_gen ~= GEN then return false end
    local role = coop8_join_role and coop8_join_role()
    return (role == "guest" or role == "joiner") and coop8_in_play ~= nil and coop8_in_play() == true
        and coop8_friend_pos ~= nil and coop8_friend_pos(os.clock()) ~= nil and not other_mode()
end
function coop8_hostworld_load_now(host)
    if not coop8_hostworld_can_ask() or W.load or W.start then return false end
    local theirs = coop8_join_host_chapter and coop8_join_host_chapter()
    if theirs and coop8_other_story and coop8_other_story(theirs, coop8_current_chapter and coop8_current_chapter()) then by_menu() return true end
    say("Getting " .. (host or host_name()) .. "'s world...")
    return coop8_hostworld_ask("asked from the co-op menu", host, function(ok, why)
        if not ok and why == WHY.story then by_menu() return end
        if not ok then say("Couldn't get " .. host_name() .. "'s world: " .. why) return end
        if not (coop8_in_play and coop8_in_play()) then return end
        if coop8_cutscene_running and coop8_cutscene_running(os.clock()) then say("Not during a cutscene") return end
        W.start = true
    end)
end
-- The menus' line and its question. open(page), back(): the menu's own.
function coop8_hostworld_line(open, back)
    return { label = function() return "Load the host's world", W.q and W.q.done and ((coop8_hostworld_progress() or 0) .. "%") or nil end,
        hint = "Loads a copy of the host's world, with your own items. A typewriter there saves your co-op progress.",
        run = function()
            local lost = coop8_coopsave_none and coop8_coopsave_none() and "You have no save: anything else you did in this game is lost."
                or "Anything else you did since your last save is lost."
            open({ title = "Load the host's world?", build = function()
                return {
                    { label = "Yes, load it", hint = (coop8_coopsave_join_hint and coop8_coopsave_join_hint(coop8_coopsave_host()) or "You keep your items.") .. " " .. lost,
                      run = function() back() coop8_hostworld_load_now() end },
                    { label = "No", hint = "Stay in this world.", run = function() back() end },
                }
            end })
        end }
end

local function loading()
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    return (stm ~= nil and safe(stm.call, stm, "get_isRunningTransition") == true) or safe(helper, "IsNowLoad") == true
end
coop8_hostworld_loading = loading                       -- (for the tests)
-- Is the friend still the one whose world this is? (Another host's world isn't a newer copy of it: their world would get
-- this one's things, review 2026-12-16.)
local function same_host(now)
    if not coop8_coopsave_host or not coop8_coopsave.coop then return true end
    if not W.host_t or now - W.host_t > 1 or now < W.host_t then W.host_t, W.host_same = now, coop8_coopsave_host() == coop8_coopsave.host end
    return W.host_same
end

-- In the host's world: there, kept fresh, not saved --------------------------------------------------------------------
local function borrowed_step(now)
    local coop = W.borrowed or (coop8_coopsave ~= nil and coop8_coopsave.coop == true)
    if not coop then W.fresh_t = nil return end
    local play = coop8_in_play and coop8_in_play() == true
    if W.landing then
        if play and coop8_settled and coop8_settled(now) then
            W.landing = nil
            W.fresh_t, W.capture = now, true
            if coop8_join_after_world then coop8_join_after_world(now) end
            -- (the save files copied before one is written; once: the newest 20 copies are kept, and a Restart lands here too)
            if coop8_net_command and not coop8_hostworld_backed then coop8_hostworld_backed = true coop8_net_command("backup coop") end
            say("You're in " .. host_name() .. "'s world. " .. (safe(coop8_coopsave_arrival) or "Your game isn't saved here."))
        end
        return
    end
    if not play then
        -- at the main menu for sure (the player is the menu's own): out of the host's world
        local pm = sdk.get_managed_singleton("app.PropsManager")
        local pl = pm and safe(pm.get_field, pm, "<Player>k__BackingField")
        -- (a load asked for that never came: forgotten)
        if W.bare and W.arm_t and now - W.arm_t > 30 and not loading() then coop8_hostworld_disarm("it never came") end
        if pl and not W.arm_t and not (coop8_coopsave and coop8_coopsave.landing) and coop8_menu_player and coop8_menu_player(pl) == true
            and not W.load and not loading() then        -- (a load from the menu: its player is there till the world is)
            set_borrowed(false, "at the main menu")
            if coop8_coopsave_leave then coop8_coopsave_leave("at the main menu") end
        end
        return
    end
    if coop8_coopsave then
        coop8_coopsave.landing = nil
        local t = coop8_settled and coop8_settled(now) and coop8_coopsave_landed and coop8_coopsave_landed()
        if t then say(t) end
    end
    if not W.borrowed then W.fresh_t = nil return end          -- (a co-op save on our own)
    local downed = coop8_revive ~= nil and coop8_revive.downed == true
    local fell = downed and not W.was_down
    W.was_down = downed
    W.fresh_t = W.fresh_t or now
    local friend = coop8_friend_pos and coop8_friend_pos(now) ~= nil and same_host(now)
    if friend or not W.alone_t or now < W.alone_t then W.alone_t, W.alone = now, false
    elseif not W.alone and now - W.alone_t > 10 then
        W.alone = true
        say((host_name():gsub("^the host", "The host")) .. " is gone. You can play on. " .. (safe(coop8_coopsave_arrival) or "Your game isn't saved here."))
    end
    -- (no copy here any more - "Reset scripts" - : a new one at once, or a Restart would give our own world)
    if (fell or now - W.fresh_t > (W.text and REFRESH_EVERY or 10)) and not W.q and friend then
        W.fresh_t = now
        coop8_hostworld_ask(fell and "we went down" or W.text and "a newer copy" or "no copy here", nil, nil)
        if W.q then W.q.refresh = true end
    elseif W.alone and now - W.fresh_t > REFRESH_EVERY and not downed and not W.job and not W.q
        and not (coop8_cutscene_running and coop8_cutscene_running(now)) then       -- (on our own: our own copy)
        W.fresh_t = now
        W.want = { own = true }
    end
end

-- Hooks: once per game, going through these globals (a reset of one script keeps them; they always reach the newest copy)
function coop8_hostworld_on_load()
    if coop8_hostworld_gen ~= GEN then return end
    local ok, e = pcall(on_load)
    if not ok then log("load error: " .. tostring(e)) end
end
-- A Restart. none: we have no save at all (the game's own Restart then hangs behind its "couldn't load" box; bot A, 2026-12-16);
-- world: the host's is here. fresh: in the host's new game with nothing of it saved yet (2026-12-22: the game's own Restart took
-- the guest to their own old save, out of the co-op game; one with no saves at all was stuck): the host's world as it is now.
-- Pure: "game" (its own), "bare" (the host's world without a save under it), "ask" (for it first)
function coop8_hostworld_retry_way(borrowed, none, world, fresh)
    if fresh then return "ask" end
    if not borrowed or not none then return "game" end
    return world and "bare" or "ask"
end
-- in the host's new game, followed from the menu, with no co-op save yet and the host still there?
function coop8_hostworld_fresh_game()
    local C = coop8_coopsave
    if W.borrowed or not C or not C.coop or C.alone or C.slot or C.from or not C.host then return false end
    return coop8_coopsave_host ~= nil and safe(coop8_coopsave_host) == C.host
end
-- -> true: the game's own Restart is skipped. (The jump comes with the next update, after coop8_kit.lua's hook has noted the Restart.)
function coop8_hostworld_on_retry()
    if coop8_hostworld_gen ~= GEN then return false end
    local t = os.clock()
    W.retry_t = t
    -- (asked first: a save made since takes the mark away. The mark alone is enough: one look that fails must not hang the game.)
    local none = W.borrowed and coop8_coopsave_none ~= nil and safe(coop8_coopsave_none) == true
    local fresh = coop8_hostworld_fresh_game()
    local way = coop8_hostworld_retry_way(W.borrowed, none or W.nosave == true, W.text ~= nil, fresh)
    if way == "game" then
        if coop8_coopsave_restart then coop8_coopsave_restart() end
        return false
    end
    if (W.bare or W.bare_start) and t - (W.arm_t or t) < 20 then return true end        -- (pressed twice: it is on its way)
    local function failed() say("Couldn't load " .. host_name() .. "'s world. Quit to the main menu and join again.") end
    local function go()
        W.fresh = fresh or nil
        if fresh then W.mine = nil end                   -- (noted in another world, if at all)
        if not W.mine then W.capture = true end          -- (after "Reset scripts": noted now, before the load starts)
        if not coop8_hostworld_load_bare(nil, true, function(ok) if not ok then failed() end end) then failed() end
    end
    if way == "bare" then go() return true end
    say("Getting " .. host_name() .. "'s world...")
    if not coop8_hostworld_ask("a Restart with no save of our own", nil, function(ok)
        -- (the world can take minutes: not for a player who has quit to the menu or started something else meanwhile)
        if not (W.borrowed or fresh and coop8_coopsave.coop) or W.retry_t ~= t or coop8_hostworld_loading() then log("the Restart was given up meanwhile") return end
        if ok then go() else failed() end
    end, in_rose() and "rose" or "main") then failed() end
    return true
end
function coop8_hostworld_on_other_start(what)
    -- (the story going on: still the host's world, and still our co-op save)
    if what:find("requestNewGameJump", 1, true) == 1 and not (coop8_own_new_game and coop8_own_new_game()) then
        if W.borrowed or (coop8_coopsave and coop8_coopsave.coop) then log("the story goes on to another chapter (" .. what .. "): nothing changes for our saves") end
        return
    end
    W.arm_t, W.retry_t, W.landing, W.bare, W.bare_start, W.fresh = nil, nil, nil, nil, nil, nil
    set_borrowed(false, what)
    if coop8_coopsave_leave then coop8_coopsave_load_next(nil) coop8_coopsave_leave(what) end
end
-- May this write of a game slot go on? coop8_coopsave.lua says; without its answer, nothing is written in a co-op world.
function coop8_hostworld_may_save(info)
    local ok, yes = pcall(function() return coop8_coopsave_may_write(sdk.to_managed_object(info):get_field("SlotNo")) end)
    if not ok then
        log("the save slots' rules failed: " .. tostring(yes))
        yes = not (W.borrowed or (safe(fs.read, "coop8_coopsave_now.txt") or ""):find("^coop ") ~= nil)
    end
    if yes ~= true then W.blocked = W.blocked + 1 end
    return yes == true
end
-- (audit 2026-12-18) each hook is put in on its own: one that fails (a type or method missing in another game version)
-- is logged, and the others and the rest of this script still load (an error here stopped the whole script).
local function install(what, f)
    local ok, e = pcall(f)
    if not ok then log("hook not installed (" .. what .. "): " .. tostring(e)) end
end
if not coop8_hostworld_hooked then
    coop8_hostworld_hooked = true
    local function hook(tn, names, pre)
        local td = sdk.find_type_definition(tn)
        for _, mt in ipairs(td and td:get_methods() or {}) do
            local n = mt:get_name()
            if names[n] then sdk.hook(mt, function(args) return pre(args, n) end, function(r) return r end) end
        end
    end
    hook("app.SaveLoadManager", { PreApplySaveData = true }, function() coop8_hostworld_on_load() end)
    hook("app.SaveLoadManager", { SaveViaStart = true }, function(args)       -- (void: skipping is safe, StartSave isn't: it returns an object)
        local ok, slot = pcall(function() return sdk.to_managed_object(args[4]):get_type_definition():get_full_name() == "app.SaveDataGameSlot" end)
        if ok and not slot then return end                                     -- the system save: options, challenges
        if not coop8_hostworld_may_save(args[3]) then return sdk.PreHookResult.SKIP_ORIGINAL end
    end)
    -- A typewriter's save (SlotSaveFlow: checkend returns 1 once a slot is picked, 2 when the screen was closed): a slot that
    -- isn't for the co-op save ends it as if it had been closed.
    for _, flow in ipairs({ "app.SlotSaveFlow", "app.SlotSaveFlowCh10" }) do        -- (the second: Shadows of Rose's typewriters)
    install(flow .. ".checkend", function() sdk.hook(sdk.find_type_definition(flow):get_method("checkend"), function(args)
        thread.get_hook_storage().flow = args[2]
    end, function(r)
        pcall(function()
            if sdk.to_int64(r) & 0xffffffff ~= 1 or not coop8_coopsave_refused then return end
            local f = sdk.to_managed_object(thread.get_hook_storage().flow)
            if f:get_type_definition():get_full_name() ~= flow or f:get_field("CurrentProc") ~= f:get_field("Proc_openGUI") then return end
            local res = f:get_field("SlotSelectResut")
            if not coop8_coopsave_refused(res:get_field("<selectSlot>k__BackingField")) then return end
            res:set_field("<selectSlot>k__BackingField", -2)               -- (as the screen's own Close leaves it)
            r = sdk.to_ptr(2)
        end)
        return r
    end) end)
    end
    local function restart() if coop8_hostworld_on_retry() == true then return sdk.PreHookResult.SKIP_ORIGINAL end end        -- (void)
    for _, tn in ipairs({ "app.GUIPauseMenu", "app.GUICh10PauseMenu" }) do hook(tn, { onRestartDecide = true }, restart) end
    for _, tn in ipairs({ "app.GUIGameOver", "app.GUICh10GameOver" }) do hook(tn, { onRestart = true }, restart) end
    -- (a load of Shadows of Rose, requestLoadGameJumpCh10, comes through PreApplySaveData like any other: judged there)
    hook("app.SceneTransitionManager", { requestNewGameJump = true, requestNewGameJumpCh10 = true },
        function(_, n) coop8_hostworld_on_other_start(n) end)
end

function coop8_hostworld_lap(ret)                       -- GameRecordManager.canLapNewGame(slot)'s answer
    if coop8_hostworld_gen ~= GEN or sdk.to_int64(ret) & 1 == 0 then return ret end
    if not coop8_hostworld_no_lap({ arm_t = W.arm_t, borrowed = W.borrowed, retry_t = W.retry_t, world = W.text ~= nil, bare = W.bare, fresh = W.fresh, landing = W.landing ~= nil }, os.clock()) then return ret end
    log("our save is a finished game: the host's world is loaded all the same, no New Game+")
    return sdk.to_ptr(0)
end
-- The slot those questions are about, for a load coop8_coopsave.lua aims at another save than the game's pick.
function coop8_hostworld_lap_aim(args)
    if coop8_hostworld_gen ~= GEN or not coop8_coopsave_lap_slot then return end
    local asked = sdk.to_int64(args[3]) & 0xFFFFFFFF
    if asked >= 0x80000000 then asked = asked - 0x100000000 end
    local to = coop8_coopsave_lap_slot(asked)
    if math.type(to) ~= "integer" or to < 0 or to == asked then return end
    args[3] = sdk.to_ptr(to)
    log("the game asks whether slot " .. asked .. " is a finished game: asked about slot " .. to .. ", where this load goes")
end
if not coop8_hostworld_lap_aim_hooked then
    coop8_hostworld_lap_aim_hooked = true
    for _, n in ipairs({ "canLapNewGame", "isLapContinuousGame" }) do
        install("GameRecordManager." .. n, function() sdk.hook(sdk.find_type_definition("app.GameRecordManager"):get_method(n), function(args)
            local ok, e = pcall(coop8_hostworld_lap_aim, args)
            if not ok then log(n .. ": " .. tostring(e)) end
        end, function(r) return r end) end)
    end
    install("GUIMainMenu.onCancelDifficulty", function() sdk.hook(sdk.find_type_definition("app.GUIMainMenu"):get_method("onCancelDifficulty"), function()          -- (void, never skipped)
        local ok, e = pcall(function() if coop8_coopsave_difficulty_cancelled then coop8_coopsave_difficulty_cancelled() end end)
        if not ok then log("onCancelDifficulty: " .. tostring(e)) end
    end, function(r) return r end) end)
end
if not coop8_hostworld_lap_hooked then
    coop8_hostworld_lap_hooked = true
    install("GameRecordManager.canLapNewGame (answer)", function() sdk.hook(sdk.find_type_definition("app.GameRecordManager"):get_method("canLapNewGame"), function() end, function(r)
        local ok, v = pcall(coop8_hostworld_lap, r)
        return ok and v or r
    end) end)
end

local err_t = -100
local function guarded(what, f, ...)
    local ok, e = pcall(f, ...)
    if not ok and os.clock() - err_t > 5 then err_t = os.clock() log(what .. " error: " .. tostring(e)) end
end
re.on_application_entry("UpdateBehavior", function()           -- (what reads the world's records: on the game's update)
    if coop8_hostworld_gen ~= GEN then return end
    local now = os.clock()
    if W.want or W.job then guarded("host", host_step, now) end
    if W.capture then W.capture = nil guarded("own things", capture_mine) end
    if W.start then W.start = nil guarded("start", start_load) end
    if W.bare_start then guarded("start without a save", bare_start) end
end)
re.on_frame(function()
    if coop8_hostworld_gen ~= GEN then return end
    local now = os.clock()
    guarded("ask", ask_step, now)
    guarded("load", load_step, now)
    guarded("frame", borrowed_step, now)
end)
log("loaded (generation " .. GEN .. ")" .. (W.borrowed and ", in the host's world" or ""))
