-- ladder_trace.lua (dev only, read-only hooks): counts calls of the methods on the ladder and event-action types, to
-- see which ones start a real climb. LT.mark() snapshots; LT.diff() lists what changed since. Hooks only count and
-- always return the original result. Hot per-frame methods are skipped.
LT = LT or { counts = {}, hooked = {} }
local skip = { update = true, lateUpdate = true, onUpdate = true, doUpdate = true, fixedUpdate = true }
local names = { "app.Ladder", "app.LadderCollider", "app.GameEventAction", "app.GameEventActionController",
    "app.EventActionController", "app.MotionJackFsm2", "app.GameEventActionBase", "app.PlayerLadder",
    "app.LadderController", "app.PlayerLadderController", "app.GameEventActionFsm", "app.EventActionTask" }
local n = 0
for _, tn in ipairs(names) do
    local td = sdk.find_type_definition(tn)
    if td then
        for _, m in ipairs(td:get_methods()) do
            local nm = m:get_name()
            local key = tn .. "." .. nm .. "/" .. m:get_num_params()
            if not LT.hooked[key] and not skip[nm] and not nm:find("^get_") and not nm:find("^%.") and not nm:find("^set_") then
                LT.hooked[key] = true
                pcall(sdk.hook, m, function() LT.counts[key] = (LT.counts[key] or 0) + 1 end, function(r) return r end)
            end
        end
    end
end
LT.mark = function() LT.base = {} for k, v in pairs(LT.counts) do LT.base[k] = v end end
LT.diff = function()
    local o = {}
    for k, v in pairs(LT.counts) do local b = LT.base and LT.base[k] or 0 if v ~= b then o[#o + 1] = k .. " +" .. (v - b) end end
    table.sort(o)
    return table.concat(o, "\n")
end
for _ in pairs(LT.hooked) do n = n + 1 end
local found = {}
for _, tn in ipairs(names) do found[#found + 1] = tn:sub(5) .. "=" .. tostring(sdk.find_type_definition(tn) ~= nil) end
return "hooked " .. n .. " | " .. table.concat(found, " ")
