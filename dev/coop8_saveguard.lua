-- coop8_saveguard.lua: DEV / BOT-TEST ONLY (never shipped). While reframework/data/coop8_nosave.txt exists and is
-- not empty, saving is switched off with the game's own switch, app.SaveLoadManager.SetPermissionSave(false),
-- re-applied every frame, so bot runs can't touch the owner's saves (both copies share one Steam save folder).
--
-- v1 skipped StartSave / SaveViaStart with a hook (SKIP_ORIGINAL). StartSave returns a RequestSaveLoadHandle; the
-- skipped call returned garbage, and copy A crashed (c0000005) at the very moment the guard counted its first
-- blocked StartSave, on entering the game after "F to continue" (2026-11-26 23:50:14). Never skip a method that
-- returns an object. The hooks below only COUNT save calls now (so a run can report whether any got through).

local seen = {}
local last_check, active = 0, false
local function guard_on()
    local now = os.clock()
    if now - last_check > 1.0 then
        last_check = now
        local t = fs.read("coop8_nosave.txt")
        active = t ~= nil and t ~= ""
    end
    return active
end
local td = sdk.find_type_definition("app.SaveLoadManager")
for _, name in ipairs({ "StartSave", "SaveAppSlotRequest", "SaveAppSystemRequest", "SaveViaStart" }) do
    local m = td and td:get_method(name)
    if m then
        sdk.hook(m, function(args)
            seen[name] = (seen[name] or 0) + 1
            -- v3: SetPermissionSave(false) alone did NOT stop the autosave (2026-11-27 00:04: both copies wrote
            -- data000.bin / data00-1.bin on entering the game). SaveViaStart returns Void, so skipping it is safe
            -- (unlike StartSave, which returns a handle).
            if name == "SaveViaStart" and guard_on() then
                seen.blocked = (seen.blocked or 0) + 1
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end, function(retval) return retval end)
    end
end
local last_report, permission = 0, "?"
re.on_frame(function()
    if not guard_on() then return end
    local mgr = sdk.get_managed_singleton("app.SaveLoadManager")
    if mgr then
        pcall(mgr.call, mgr, "SetPermissionSave", false)
        local ok, p = pcall(mgr.call, mgr, "IsPermissionSave")
        permission = ok and tostring(p) or "?"
    end
    local now = os.clock()
    if now - last_report > 1.0 then
        last_report = now
        local s = {}
        for k, v in pairs(seen) do s[#s + 1] = "called " .. k .. " " .. v end
        pcall(fs.write, "coop8_saveguard.txt", "active=true permission=" .. permission .. "\n" .. table.concat(s, "\n") .. "\n")
    end
end)
