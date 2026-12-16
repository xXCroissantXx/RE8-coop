-- BOT ONLY (both save blocks needed: sv_probe.lua and the guard). Traces app.SlotSaveFlow; SF.choose = n, then the screen's own
-- Close (sv_cancel.lua): the flow gets "slot n picked" instead. No confirm is pressed.
assert(SV and SV.hooked and (fs.read("coop8_nosave.txt") or "") ~= "", "no blocks")
SF = SF or {}
SF.seen = {}
local function add(t) local l = SF.seen if l[#l] ~= t then l[#l + 1] = t end end
local function st(f)
    local r = f:get_field("SlotSelectResut")
    return string.format("proc=%s guirno=%s slot=%s cancel=%s over=%s title=%s res=%s/%s", tostring(f:get_field("CurrentProc")), tostring(f:get_field("GUIRno")),
        tostring(f:get_field("SelectSlotNumer")), tostring(f:get_field("Cancel")), tostring(f:get_field("isOverwriteClearData")), tostring(f:get_field("isReturnTitle")),
        r and tostring(r:get_field("<selectSlot>k__BackingField")), r and tostring(r:get_field("<needRetry>k__BackingField")))
end
if not SF.hooked then
    SF.hooked = true
    for _, m in ipairs(sdk.find_type_definition("app.SlotSaveFlow"):get_methods()) do
        local n = m:get_name()
        if n ~= ".ctor" then
            sdk.hook(m, function(args)
                local f = sdk.to_managed_object(args[2])
                thread.get_hook_storage().f = f
                SF.flow = f:add_ref()
                pcall(function() add("> " .. n .. " " .. st(f)) end)
            end, function(r)
                pcall(function()
                    local f = thread.get_hook_storage().f
                    if n == "guiUpdate" and not SF.off and SF.choose and not SF.done and sdk.to_int64(r) & 0xffffffff == 2 then
                        SF.done = true          -- (closed with the screen's own Close, sv_cancel.lua: it hides itself, as after a pick)
                        f:get_field("SlotSelectResut"):set_field("<selectSlot>k__BackingField", SF.choose)
                        r = sdk.to_ptr(1)
                    end
                    add("< " .. n .. " = " .. (sdk.to_int64(r) & 0xffffffff) .. " " .. st(f))
                end)
                return r
            end)
        end
    end
end
return "tracing"
