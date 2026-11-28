-- crate_trace.lua (dev only, read-only hooks): counts calls of every method on the props types, to see which ones
-- a real crate break goes through. CT.mark() snapshots; CT.diff() lists what changed since. Hot per-frame methods
-- (update, lateUpdate, getters) are skipped. Hooks only count and always return the original result.
CT = CT or { counts = {}, hooked = {} }
local skip = { update = true, lateUpdate = true, onUpdate = true, doUpdate = true, set_tags = true, set_Camera = true, set_Player = true }
for _, tn in ipairs({ "app.PropsConfigure", "app.PropsBreakItemBoxParam", "app.PropsUpdater", "app.PropsOrder",
    "app.PropsDamageController", "app.PropsMotionDestruct", "app.PropsCore", "app.PropsSpawnController",
    "app.PropsOrderRequestExecuter", "app.ActivateCommonObjectParameter", "app.PropsChangeMesh" }) do
    local td = sdk.find_type_definition(tn)
    if td then
        for _, m in ipairs(td:get_methods()) do
            local nm = m:get_name()
            local key = tn .. "." .. nm .. "/" .. m:get_num_params()
            if not CT.hooked[key] and not skip[nm] and not nm:find("^get_") and not nm:find("^%.") then
                CT.hooked[key] = true
                pcall(sdk.hook, m, function() CT.counts[key] = (CT.counts[key] or 0) + 1 end, function(r) return r end)
            end
        end
    end
end
CT.mark = function() CT.base = {} for k, v in pairs(CT.counts) do CT.base[k] = v end end
CT.diff = function()
    local o = {}
    for k, v in pairs(CT.counts) do local b = CT.base and CT.base[k] or 0 if v ~= b then o[#o + 1] = k .. " +" .. (v - b) end end
    table.sort(o)
    return table.concat(o, "\n")
end
local n = 0 for _ in pairs(CT.hooked) do n = n + 1 end
return "hooked " .. n
