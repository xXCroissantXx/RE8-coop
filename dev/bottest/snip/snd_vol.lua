-- snd_vol.lua (dev only): the engine's own four volumes, and the player's options for them
local td = sdk.find_type_definition("via.wwise.WwiseManager")
local w = sdk.get_native_singleton("via.wwise.WwiseManager")
local o = { "native " .. tostring(w ~= nil) .. " managed " .. tostring(sdk.get_managed_singleton("via.wwise.WwiseManager") ~= nil) }
for _, n in ipairs({ "Dialog", "Music", "SE", "System" }) do
    for _, g in ipairs({ "get_Volume" .. n, "get_Volume" .. n .. "GameParameterId", "get_Volume" .. n .. "GameParameterIdName" }) do
        o[#o + 1] = g .. "=" .. tostring(select(2, pcall(function() return w and sdk.call_native_func(w, td, g) or td:get_method(g):call(nil) end)))
    end
end
return table.concat(o, " ")
