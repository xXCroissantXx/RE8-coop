-- _markrec.lua (dev only): saved props named in MARK_WHAT ({ name prefix = finished state }): id, tree node, saved state's hash; MARK_DO = true
-- finishes them here first, tree and save record both (as the player who did it has them), the first of each prefix only
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local o, had = {}, {}
local all = {}
for _, c in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.PropsBehaviorTreeSave")))) do pcall(function()
    local g = c:call("get_GameObject") local p = g:call("get_Transform"):call("get_Position")
    all[#all + 1] = { string.format("%s@%.1f,%.1f,%.1f", g:call("get_Name"), p.x, p.y, p.z), g, c } end) end
table.sort(all, function(a, b) return a[1] < b[1] end)
for _, e in ipairs(all) do for pre, st in pairs(MARK_WHAT) do if e[1]:find(pre, 1, true) == 1 and not had[pre] then pcall(function()
    local bt = e[2]:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
    if (bt:call("getTreeCount") or 0) == 0 then return end
    had[pre] = true
    if MARK_DO then bt:call("setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", st, 0, nil) e[3]:call("AddPropsBehaviorTreeMarker", st, 0) end
    local l = e[3]:call("GetSaveSection"):get_field("TreeInfo")
    o[#o + 1] = e[1] .. " " .. tostring(bt:call("getCurrentNodeName", 0)):gsub(" ", "_") .. " " .. (l:call("get_Count") > 0 and string.format("%x", l:call("get_Item", 0):get_field("StateNameHash")) or "-")
end) end end end
MARK_DO = nil
return table.concat(o, "\n")
