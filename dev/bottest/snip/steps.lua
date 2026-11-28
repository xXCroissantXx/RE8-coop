-- Read-only: every story step this chapter has, from the numbered folders "<flow>_<N>" (under any object).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local nums = coop8_story_numbers() or {}
local steps = {}
for _, tn in ipairs({ "via.behaviortree.BehaviorTree", "app.GameEventSetting", "app.EnemyGenerateController" }) do
    for _, c in ipairs(B.find_all(tn)) do
        local go = safe(c.call, c, "get_GameObject")
        local f = go and safe(go.call, go, "get_Folder")
        local p = f and safe(f.call, f, "get_Path") or ""
        for seg in p:gmatch("[^/]+") do
            local flow, n = seg:match("^(.-)_(%d+)$")
            if flow and nums[flow] ~= nil then steps[flow] = steps[flow] or {} steps[flow][tonumber(n)] = true end
        end
    end
end
local out = {}
for flow, t in pairs(steps) do
    local l = {}
    for n in pairs(t) do l[#l + 1] = n end
    table.sort(l)
    out[#out + 1] = flow .. "=" .. nums[flow] .. ": " .. table.concat(l, " ")
end
table.sort(out)
return table.concat(out, "\n")
