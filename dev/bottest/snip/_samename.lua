-- dev only, read-only: every GameObject named SN_NAME near SN_POS (by its BehaviorTree / Colliders / Mesh components)
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local name = SN_NAME or "sm83_258_WoodBaricade_00_Break"
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local seen, out = {}, {}
for _, tn in ipairs({ "via.behaviortree.BehaviorTree", "via.physics.Colliders", "via.render.Mesh" }) do
    for _, c in ipairs(scene:call("findComponents(System.Type)", sdk.typeof(tn)):get_elements()) do
        local go = safe(c.call, c, "get_GameObject")
        if go and safe(go.call, go, "get_Name") == name then
            local a = go:get_address()
            if not seen[a] then
                seen[a] = true
                local p = go:call("get_Transform"):call("get_Position")
                local bt = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
                local col = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.physics.Colliders"))
                local par = safe(function() return go:call("get_Transform"):call("get_Parent"):call("get_GameObject"):call("get_Name") end)
                local kids = {}
                local ch = safe(function() return go:call("get_Transform"):call("get_Child") end)
                while ch and #kids < 12 do local g = ch:call("get_GameObject") kids[#kids + 1] = g:call("get_Name") .. (g:call("get_DrawSelf") and "" or "(h)") ch = safe(ch.call, ch, "get_Next") end
                out[#out + 1] = string.format("%x at %.1f %.1f %.1f parent=%s draw=%s tree=%s colliders=%s kids: %s", a, p.x, p.y, p.z, tostring(par),
                    tostring(safe(go.call, go, "get_DrawSelf")), tostring(bt and safe(bt.call, bt, "getCurrentNodeName", 0)), tostring(col and safe(col.call, col, "get_Enabled")), table.concat(kids, ","))
            end
        end
    end
end
return #out .. " objects\n" .. table.concat(out, "\n")
