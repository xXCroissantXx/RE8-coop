-- dev only, read-only: our player's weapon clip list for the bank type in hand (Motion.TargetBankType): id = name,
-- only names matching CL_PAT (default attacks / aim / pose)
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local pm = sdk.get_managed_singleton("app.PropsManager")
local go = pm:get_field("<Player>k__BackingField")
local mo = go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
local by
for _, mt in ipairs(sdk.find_type_definition("via.motion.Motion"):get_methods()) do
    if mt:get_name() == "getMotionInfoByIndex" and #(mt:get_param_types() or {}) == 3 then by = mt end
end
local bt = safe(mo.call, mo, "get_TargetBankType")
local out, seen = {}, {}
local n = safe(mo.call, mo, "getMotionCount", 0) or 0
for i = 0, n - 1 do
    local info = sdk.create_instance("via.motion.MotionInfo"):add_ref()
    safe(info.call, info, ".ctor")
    if pcall(by.call, by, mo, 0, i, info) then
        local id, nm = safe(info.call, info, "get_MotionID"), safe(info.call, info, "get_MotionName")
        if id and nm and not seen[id] and (nm:find(CL_PAT or "Attack") or nm:find("Shot") or nm:find("Stab") or nm:find("Slash") or nm:find("Pose") or nm:find("Aim")) then
            seen[id] = true
            out[#out + 1] = string.format("%d=%s", id, nm)
        end
    end
end
table.sort(out)
return "bank type " .. tostring(bt) .. ", " .. n .. " clips; matching:\n" .. table.concat(out, "\n")
