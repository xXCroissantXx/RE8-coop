-- ns_hide.lua (dev only): while NS_HIDE is true this copy's game finds no used save slot (its own table lookups answer
-- "empty", its newest slot is -1), so its own main menu has no Continue and no Load Game (bot A, 2026-12-16), and the mod is
-- told there are no save files. Nothing on the disk is touched, only what is read back. NS_SEEN counts the lookups.
NS_SEEN = NS_SEEN or {}
if not NS_HOOKED then
    NS_HOOKED = {}
    local t = sdk.find_type_definition("via.storage.saveService.SaveService")
    for _, n in ipairs({ "findSaveFileDetailTbl", "getSaveFileDetailTbl", "getSaveFileDetail", "isUseSlot", "checkExisting", "getUseSlotList", "getUseSlotListNoUpdate",
        "getShowSaveDataList", "get_LastTimeStampSlot", "get_UseSlotLast", "get_SaveSlotLast", "getSaveFileDetailTblCount" }) do
        local m = t:get_method(n)
        local ok, e = pcall(sdk.hook, m, function(args)
            -- (NS_SHOW: that one slot stays visible; the slot is the function's only argument)
            thread.get_hook_storage().shown = n == "findSaveFileDetailTbl" and NS_SHOW ~= nil and sdk.to_int64(args[2]) & 0xffffffff == NS_SHOW
        end, function(r)
            NS_SEEN[n] = (NS_SEEN[n] or 0) + 1
            if NS_HIDE and not thread.get_hook_storage().shown and (n == "findSaveFileDetailTbl" or n == "getSaveFileDetailTbl" or n == "isUseSlot") then return sdk.to_ptr(0) end
            if NS_HIDE and n == "get_LastTimeStampSlot" then return sdk.to_ptr(NS_SHOW or -1) end
            return r
        end)
        NS_HOOKED[n] = ok and "hooked" or tostring(e)
    end
end
if coop8_coopsave_disk and not NS_DISK then
    NS_DISK = coop8_coopsave_disk
    coop8_coopsave_disk = function() if NS_HIDE then return NS_SHOW and 1 or 0 end return NS_DISK() end
end
local o = {}
for n, w in pairs(NS_HOOKED) do o[#o + 1] = n .. " " .. w end
return table.concat(o, "; ")
