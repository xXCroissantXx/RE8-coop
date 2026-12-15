-- t_check_census.lua (dev test): the world check's census (coop8_check.lua) on a village save (bots: slot 3): every
-- saved record (loaded ones in the save-marker list and the scene, stored ones in the room records) under its own Guid
-- as 32 hex, its state as text without Guids or positions, a stable hash, and the story's flows. (Until 2026-12-07 it
-- named the barn-house save's iron door and shells; the bots' saves no longer have that place.)
if not (coop8_check_key and coop8_check_state and coop8_check_hash and coop8_check_census_now and coop8_check_story) then
    return "FAIL: no census functions"
end
local bad, notes = {}, {}
local function holder() return sdk.find_type_definition("app.GlobalService"):get_method("get_sSaveMarkerHolder"):call(nil) end
local function comp_named(want_type)
    local l = holder():get_field("SaveMarkerList")
    for i = 0, l:call("get_Count") - 1 do
        local units = l:call("get_Item", i):get_field("SaveSection")
        for k = 0, units:call("get_Count") - 1 do
            local cl = units:call("get_Item", k):get_field("SaveComponent")
            for j = 0, cl:call("get_Count") - 1 do
                local c = cl:call("get_Item", j)
                local ok, tn = pcall(function() return c:get_type_definition():get_full_name() end)
                if ok and tn == want_type then return c end
            end
        end
    end
end
local door = comp_named("app.DoorBehavior")
local shells = comp_named("app.Spawn.ItemSpawnInfo")
if not (door and shells) then return "SKIP: no door / item spot in the save markers (load slot 3)" end
local dsec = door:call("GetSaveSection")
local g = dsec:get_field("SaveGuid")
local want = string.format("%08x%04x%04x", g:get_field("mData1"), g:get_field("mData2"), g:get_field("mData3"))
for i = 0, 7 do want = want .. string.format("%02x", g:get_field("mData4_" .. i)) end
local dkey = coop8_check_key(g)
if dkey ~= want then bad[#bad + 1] = "door key " .. tostring(dkey) .. " (want " .. want .. ")" end
if not (type(dkey) == "string" and dkey:match("^%x+$") and #dkey == 32) then bad[#bad + 1] = "key not 32 hex" end

local t0 = os.clock()
local c1 = coop8_check_census_now()
local full_ms = (os.clock() - t0) * 1000
local c2 = coop8_check_census_now()
local loaded, stored, unstable = 0, 0, 0
for k, e in pairs(c1) do
    if e.stored then stored = stored + 1 else loaded = loaded + 1 end
    if not c2[k] or c2[k].hash ~= e.hash then
        unstable = unstable + 1
        if unstable <= 3 then
            local a, b = e.state, c2[k] and c2[k].state or "-"
            local i = 1
            while i <= #a and a:sub(i, i) == b:sub(i, i) do i = i + 1 end
            notes[#notes + 1] = string.format("unstable %s %s: %s | %s", e.kind:gsub("^app%.", ""), e.stored and "stored" or "loaded",
                a:sub(math.max(1, i - 30), i + 30), b:sub(math.max(1, i - 30), i + 30))
        end
    end
    if not (type(k) == "string" and #k == 32) then bad[#bad + 1] = "bad key " .. tostring(k) break end
end
for k in pairs(c2) do if not c1[k] then unstable = unstable + 1 end end
if unstable > 0 then bad[#bad + 1] = unstable .. " records changed between two censuses" end
if loaded < 300 then bad[#bad + 1] = "only " .. loaded .. " loaded records" end
if stored < 1 then bad[#bad + 1] = "no stored records" end
notes[#notes + 1] = string.format("full census %.1f ms", full_ms)

local sk = coop8_check_key(shells:call("GetSaveSection"):get_field("SaveGuid"))
local se = c1[sk]
if not se then bad[#bad + 1] = "item spot not in the census" else
    if not se.state:find("ItemStackNum=", 1, true) then bad[#bad + 1] = "shells state lacks ItemStackNum" end
    if se.state:find("Position", 1, true) or se.state:find("Rotation", 1, true) then bad[#bad + 1] = "shells state has a position" end
    if se.state:find("SaveGuid", 1, true) or se.state:find("SectionName", 1, true) then bad[#bad + 1] = "shells state has Guid/SectionName" end
end

-- a loaded record is rebuilt from its object at each GetSaveSection, so the flip is made on a stored door record
local rs = holder():get_field("SaveRoomDataList")
local sdoor
for i = 0, rs:call("get_Count") - 1 do
    local r = rs:call("get_Item", i)
    if r:get_type_definition():get_full_name() == "app.SaveDataSection_Door" then sdoor = r break end
end
if not sdoor then bad[#bad + 1] = "no stored door record" else
    local skey = coop8_check_key(sdoor:get_field("SaveGuid"))
    local was = sdoor:get_field("InnerLock")
    sdoor:set_field("InnerLock", not was)
    local c3 = coop8_check_census_now()
    sdoor:set_field("InnerLock", was)
    local changed = {}
    for k, e in pairs(c1) do if c3[k] and c3[k].hash ~= e.hash then changed[#changed + 1] = k end end
    if not (#changed == 1 and changed[1] == skey) then bad[#bad + 1] = "after a stored door's lock flip " .. #changed .. " hashes changed (want only that door's)" end
end
local nrec = loaded + stored
local per_frame_ms = full_ms / math.max(1, nrec) * (coop8_check.per_frame or 0)
notes[#notes + 1] = string.format("~%.2f ms per census frame (%d records a frame)", per_frame_ms, coop8_check.per_frame or 0)
if per_frame_ms > 0.3 then bad[#bad + 1] = string.format("census frame ~%.2f ms (budget 0.3)", per_frame_ms) end

local st = coop8_check_story()
local nf = 0 for _ in pairs(st) do nf = nf + 1 end
if nf < 20 then bad[#bad + 1] = nf .. " flows (want the chapter's, 20 or more)" end
if type(st.c02_1_Main) ~= "number" then bad[#bad + 1] = "c02_1_Main=" .. tostring(st.c02_1_Main) .. " (want a number)" end
notes[#notes + 1] = nf .. " flows"

return (#bad == 0 and string.format("PASS %d %d ", loaded, stored) or "FAIL ") .. table.concat(notes, "; ")
    .. (#bad > 0 and ("; problems: " .. table.concat(bad, "; ")) or "")
