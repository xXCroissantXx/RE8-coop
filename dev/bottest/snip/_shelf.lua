-- _shelf.lua (probe): props and doors within SH_R m of SH_X,SH_Y,SH_Z whose name holds SH_PAT: place, turn, first joints, tree state
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local o, seen = {}, {}
for _, ty in ipairs({ "via.motion.MotionFsm2", "via.behaviortree.BehaviorTree" }) do
    for _, c in pairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof(ty)))) do
        local ok, s = pcall(function()
            local g = c:call("get_GameObject") local n = g:call("get_Name")
            if not n:find(SH_PAT) then return nil end
            local t = g:call("get_Transform") local p, e = t:call("get_Position"), t:call("get_EulerAngle")
            local key = ty .. n .. p.x if seen[key] then return nil end seen[key] = true
            local nodes = {} pcall(function() nodes[1] = tostring(c:call("getCurrentNodeName", 0)) end)
            local js = {} for i, j in ipairs(coop8_elements(t:call("get_Joints"))) do if i <= 6 then local jp = j:call("get_Position") js[#js + 1] = string.format("%s %.2f,%.2f,%.2f", j:call("get_Name"), jp.x, jp.y, jp.z) end end
            return string.format("%s [%s] at %.2f,%.2f,%.2f yaw %.2f draw=%s node=%s | %s", n, ty:match("[^.]+$"), p.x, p.y, p.z, e.y, tostring(g:call("get_DrawSelf")), nodes[1] or "?", table.concat(js, "; "))
        end)
        if ok and s then o[#o + 1] = s elseif not ok then o[#o + 1] = "ERR " .. tostring(s):sub(1, 120) end
        if #o > 20 then break end
    end
end
local m = B.player():call("get_Transform"):call("get_Position")
o[#o + 1] = string.format("me %.1f,%.1f,%.1f", m.x, m.y, m.z)
return table.concat(o, string.char(10))
