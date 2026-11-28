local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local out = {}
for _, tn in ipairs({ "via.behaviortree.BehaviorTree", "via.motion.MotionFsm2", "app.GameEventTriggerManager", "app.PropsBehaviorTreeSave" }) do
    local list = B.find_all(tn)
    out[#out + 1] = "## " .. tn .. " " .. #list
    local rows = {}
    for _, c in ipairs(list) do
        local go = c:call("get_GameObject")
        local f = safe(go.call, go, "get_Folder")
        rows[#rows + 1] = tostring(go:call("get_Name")) .. "\t" .. tostring(f and safe(f.call, f, "get_Path"))
    end
    table.sort(rows)
    for i = 1, math.min(#rows, 150) do out[#out + 1] = rows[i] end
end
fs.write("coop8_out.txt", table.concat(out, "\n"))
return #out
