-- t_split_save.lua (live, a split-screen copy with the save guard on): our gate at SaveViaStart. T_SPLIT_DO: "ask", "wrong", "look"
local s, T = coop8_split, "via.storage.saveService.SaveService"
local function call(n, ...) return sdk.call_native_func(sdk.get_native_singleton(T), sdk.find_type_definition(T), n, ...) end
local function path() return sdk.find_type_definition(T):get_method("get_SaveMountPath"):is_static() and sdk.find_type_definition(T):get_method("get_SaveMountPath"):call(nil) or call("get_SaveMountPath") end
if T_SPLIT_DO == "wrong" then       -- the normal folder, set and asked about in one go: refused; then back
    local m = sdk.find_type_definition(T):get_method("set_SaveMountPath")
    local function set(p) if m:is_static() then m:call(nil, p) else call("set_SaveMountPath", p) end end
    set("./win64_save") local got, gate = path(), s.gate() set("./win64_save_split" .. coop8_split_player())
    return "path " .. tostring(got) .. " gate " .. tostring(gate) .. " back " .. tostring(path()) .. " " .. tostring(s.gate())
end
return "player " .. tostring(coop8_split_player()) .. " path " .. tostring(path()) .. " save " .. tostring(s.save) .. " passed " .. tostring(s.passed) .. " refused " .. tostring(s.refused)
    .. " cfg " .. tostring(s.cfg and table.concat(s.cfg.inputs, ",")) .. " hook " .. tostring(coop8_split_save_hook)
