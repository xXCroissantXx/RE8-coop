-- anim_catalog.lua (dev only, read-only): every animation bank on the local player and every clip in it.
-- Writes reframework/data/coop8_anim_catalog.txt:
--   BANK <i> name=<name> id=<bank id> type=<bank type> mask=<type mask bit> list=<motlist path>
--   CLIP bank=<bank id> type=<target bank type> idx=<i> id=<motion id> frames=<end frame> name=<clip name>
-- Clips are read per target bank type: Motion.TargetBankType picks which weapon's lists are used, so the lister
-- walks the bank types that the banks name (BankType of each list) and lists the clips with each one selected,
-- then puts the player's own type back.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local pm = sdk.get_managed_singleton("app.PropsManager")
local go = pm and pm:get_field("<Player>k__BackingField")
local m = go and go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
if not m then return "no player" end
local out = {}
local n = m:call("getActiveMotionBankCount") or 0
local types, bank_ids = {}, {}
for i = 0, n - 1 do
    local b = m:call("getActiveMotionBank", i)
    if b then
        local ml = safe(b.call, b, "get_MotionList")
        local path = ml and safe(ml.call, ml, "get_ResourcePath") or "?"
        local bt, id = safe(b.call, b, "get_BankType") or 0, safe(b.call, b, "get_BankID") or 0
        out[#out + 1] = string.format("BANK %d name=%s id=%d type=%d mask=%s list=%s", i, tostring(safe(b.call, b, "get_Name")), id, bt,
            tostring(safe(b.call, b, "get_BankTypeMaskBit")), path)
        types[bt] = true
        bank_ids[id] = true
    end
end
local info_td = sdk.find_type_definition("via.motion.MotionInfo")
local by_idx = nil
for _, mt in ipairs(sdk.find_type_definition("via.motion.Motion"):get_methods()) do
    if mt:get_name() == "getMotionInfoByIndex" and #mt:get_param_types() == 3 then by_idx = mt end
end
local own = m:call("get_TargetBankType")
local function list_clips(bt)
    for id in pairs(bank_ids) do
        local cnt = safe(m.call, m, "getMotionCount", id) or 0
        for i = 0, cnt - 1 do
            local info = sdk.create_instance("via.motion.MotionInfo")
            if info then info = info:add_ref() safe(info.call, info, ".ctor") end
            local ok = by_idx and pcall(by_idx.call, by_idx, m, id, i, info)
            if ok then
                local mid = safe(info.call, info, "get_MotionID")
                local nm = safe(info.call, info, "get_MotionName")
                local fr = safe(info.call, info, "get_MotionEndFrame")
                out[#out + 1] = string.format("CLIP bank=%d type=%d idx=%d id=%s frames=%s name=%s", id, bt, i, tostring(mid), tostring(fr), tostring(nm))
            end
        end
    end
end
local tl = {}
for t in pairs(types) do tl[#tl + 1] = t end
table.sort(tl)
for _, t in ipairs(tl) do
    pcall(m.call, m, "set_TargetBankType", t)
    pcall(m.call, m, "setupMotionBank")
    list_clips(t)
end
pcall(m.call, m, "set_TargetBankType", own)
pcall(m.call, m, "setupMotionBank")
fs.write("coop8_anim_catalog.txt", table.concat(out, "\n") .. "\n")
return #out .. " lines; bank types " .. table.concat(tl, ",") .. "; own type " .. tostring(own)
