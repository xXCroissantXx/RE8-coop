-- BOT ONLY. Notes what SaveViaStart is given, and skips it itself too (besides dev/coop8_saveguard.lua). SV.arm: ready.
SV = SV or { seen = {} }
if not SV.hooked then
    SV.hooked = true
    local td = sdk.find_type_definition("app.SaveLoadManager")
    sdk.hook(td:get_method("SaveViaStart"), function(args)
        pcall(function()
            local info, what = sdk.to_managed_object(args[3]), sdk.to_managed_object(args[4])
            local d = sdk.to_managed_object(args[5])
            local n = what and what:get_type_definition():get_full_name()
            local cnt = n == "app.SaveDataGameSlot" and what:get_field("SaveList"):call("get_Count") or "-"
            SV.seen[#SV.seen + 1] = string.format("SaveViaStart slot=%s %s records=%s title=[%s] sub=[%s] detail=[%s]", tostring(info:get_field("SlotNo")), tostring(n), tostring(cnt),
                tostring(d and d:call("get_Title")), tostring(d and d:call("get_SubTitle")), tostring(d and d:call("get_Detail")))
        end)
        return sdk.PreHookResult.SKIP_ORIGINAL
    end, function(r) return r end)
    sdk.hook(td:get_method("StartSave"), function(args)
        SV.seen[#SV.seen + 1] = string.format("StartSave type=%d slot=%d new=%d inherit=%d", sdk.to_int64(args[4]) & 0xffffffff, sdk.to_int64(args[5]) & 0xffffffff, sdk.to_int64(args[6]) & 1, sdk.to_int64(args[7]) & 1)
    end, function(r) return r end)
end
local s = sdk.find_type_definition("via.storage.saveService.SaveService")
local function g(n) local ok, r = pcall(function() return s:get_method(n):call(nil) end) return ok and tostring(r) or "error" end
local function mask(t) return (t:gsub("userdata([\\/])%d+", "userdata%1<acct>"):gsub("%d%d%d%d%d%d%d%d+", "<n>"):gsub("Users([\\/])[^\\/]+", "Users%1<me>")) end
local out = { "mount=[" .. mask(g("get_SaveMountPath")) .. "] dir=[" .. mask(g("get_SaveDirectoryPath")) .. "] title=[" .. mask(g("get_TitleID")) .. "] lastslot=" .. g("get_SaveSlotLast")
    .. " newest=" .. g("get_LastTimeStampSlot") .. " mode=" .. g("get_SaveServiceMode") .. " seg=" .. g("get_SaveServiceSegment") }
for i = 0, 5 do
    local ok, d = pcall(function() return s:get_method("findSaveFileDetailTbl"):call(nil, i) end)
    out[#out + 1] = i .. ": " .. (ok and d and string.format("slot=%s empty=%s title=[%s] sub=[%s] detail=[%s] max=%s/%s/%s", tostring(d:call("get_Slot")), tostring(d:call("get_EmptyData")), tostring(d:call("get_Title")),
        tostring(d:call("get_SubTitle")), tostring(d:call("get_Detail")), tostring(d:call("get_TitleMaxSize")), tostring(d:call("get_SubTitleMaxSize")), tostring(d:call("get_DetailMaxSize"))) or "none")
end
return table.concat(out, string.char(10))
