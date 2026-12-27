-- snd_set.lua (dev only): SND_V = { Music = 0.0, ... } sent to Wwise as game parameters; what the engine says after
local td = sdk.find_type_definition("via.wwise.WwiseManager")
local w = sdk.get_native_singleton("via.wwise.WwiseManager")
local o = {}
for n, v in pairs(SND_V) do
    sdk.call_native_func(w, td, "set_Volume" .. n, v)
    local p = sdk.create_instance("via.wwise.WwiseSetGameParameterParam"):add_ref()
    p:call("set_Global", true) p:call("set_GameParameterId", sdk.call_native_func(w, td, "get_Volume" .. n .. "GameParameterId")) p:call("set_Value", v)
    local ok, e = pcall(function() td:get_method("executeSetGameParameter(via.wwise.WwiseSetGameParameterParam, System.UInt32)"):call(nil, p, 0) end)
    o[#o + 1] = n .. " " .. tostring(p:call("get_Value")) .. " " .. tostring(ok) .. " " .. tostring(e) .. " now " .. tostring(sdk.call_native_func(w, td, "get_Volume" .. n))
end
return table.concat(o, "; ")
