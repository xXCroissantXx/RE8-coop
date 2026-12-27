-- snd_probe.lua (dev only): which numbers the game's own sound options set in Wwise. SND.calls fills when updateSoundOption runs.
SND = SND or { calls = {} }
if not SND.hooked then SND.hooked = true
    for _, m in ipairs(sdk.find_type_definition("via.wwise.WwiseManager"):get_methods()) do
        if m:get_name() == "executeSetGameParameter" then
            local np = #(m:get_param_types() or {})
            sdk.hook(m, function(a)
                if not SND.on then return end
                local t = { np }
                for i = 2, 2 + np do t[#t + 1] = string.format("%x/%.2f", sdk.to_int64(a[i]) & 0xffffffff, sdk.to_float(a[i])) end
                SND.calls[#SND.calls + 1] = table.concat(t, " ")
            end, function(r) return r end)
        end
    end
end
local w = sdk.get_managed_singleton("app.WwiseManagerApp")
SND.calls, SND.on = {}, true
w:call("updateSoundOption")
SND.on = false
local o = {}
for _, f in ipairs({ "DefaultVolumeDialog", "DefaultVolumeMusic", "DefaultVolumeSE", "DefaultVolumeSystem" }) do o[#o + 1] = f .. string.format("=%x", w:get_field(f)) end
local g = sdk.get_managed_singleton("app.GameOptionManager")
for _, f in ipairs({ "VolumeBGM", "VolumeSE", "VolumeSystem" }) do
    local id = sdk.find_type_definition("app.GameOptionDefineNames"):get_field(f):get_data(nil)
    o[#o + 1] = f .. "=" .. tostring(id) .. "->" .. tostring(select(2, pcall(g.call, g, "getSingleValue", id)))
end
return table.concat(o, " ") .. string.char(10) .. table.concat(SND.calls, string.char(10))
