-- _splitguard.lua (dev test split_real.py, put in a copy's autorun as zz_splitguard.lua): this copy's save folder is the one named in
-- data/splitsave_target.txt, and SaveViaStart (every write to a slot and the system save goes through it) is skipped unless the
-- game says at that moment that it is that folder. The normal folder is never let through; anything unreadable is skipped.
local T = "via.storage.saveService.SaveService"
local want = (fs.read("splitsave_target.txt") or ""):match("^%s*(%./win64_save_split[12])%s*$")
SPLITG = { want = want, log = {} }
local function call(n, ...)
    local h, t, a = sdk.get_native_singleton(T), sdk.find_type_definition(T), table.pack(...)
    local ok, v = pcall(function()
        local m = t:get_method(n)
        if m:is_static() then return m:call(nil, table.unpack(a)) end
        return sdk.call_native_func(h, t, n, table.unpack(a))
    end)
    return ok and v or nil
end
SPLITG.call = call
local function note(s) SPLITG.log[#SPLITG.log + 1] = string.format("%.1f %s", os.clock(), s) pcall(fs.write, "splitsave_log.txt", table.concat(SPLITG.log, "\n") .. "\n") end
note("loaded: want=" .. tostring(want) .. " path=" .. tostring(call("get_SaveMountPath")) .. " count=" .. tostring(call("getSaveFileDetailTblCount")))
if want then call("set_SaveMountPath", want) end
note("path now " .. tostring(call("get_SaveMountPath")))
sdk.hook(sdk.find_type_definition("app.SaveLoadManager"):get_method("SaveViaStart"), function(args)
    local ok, what = pcall(function()
        return sdk.to_managed_object(args[4]):get_type_definition():get_full_name() .. " slot " .. tostring(sdk.to_managed_object(args[3]):get_field("SlotNo"))
    end)
    local path = call("get_SaveMountPath")
    local pass = want ~= nil and path == want
    note((ok and what or "unreadable") .. " to " .. tostring(path) .. (pass and " PASS" or " REFUSED"))
    if not pass then return sdk.PreHookResult.SKIP_ORIGINAL end
end, function(r) return r end)
local last
re.on_frame(function()
    local c = tostring(call("get_SaveMountPath")) .. " count=" .. tostring(call("getSaveFileDetailTblCount")) .. " error=" .. tostring(call("get_LastErrorCode"))
    if c ~= last then last = c note(c) end
end)
