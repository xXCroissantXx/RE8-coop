-- dev only, read-only: props whose behaviour tree has a KickCheck node (barricades kicked down), with their parts
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local out = {}
for _, bt in ipairs(scene:call("findComponents(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree")):get_elements()) do
    if safe(bt.call, bt, "hasNode(System.String)", "KickCheck") then
        local go = bt:call("get_GameObject")
        local p = go:call("get_Transform"):call("get_Position")
        local col = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.physics.Colliders"))
        local kids = {}
        local ch = safe(function() return go:call("get_Transform"):call("get_Child") end)
        while ch and #kids < 12 do local g = ch:call("get_GameObject") kids[#kids + 1] = g:call("get_Name") .. (g:call("get_DrawSelf") and "" or "(h)") ch = safe(ch.call, ch, "get_Next") end
        local has = {}
        for _, n in ipairs({ "InteractCheck", "KickCheck", "End", "Break", "Broken", "Kick" }) do if safe(bt.call, bt, "hasNode(System.String)", n) then has[#has + 1] = n end end
        out[#out + 1] = string.format("%s@%.1f,%.1f,%.1f now=%s has=%s draw=%s colliders=%s kids: %s", go:call("get_Name"), p.x, p.y, p.z,
            tostring(safe(bt.call, bt, "getCurrentNodeName", 0)), table.concat(has, ","), tostring(safe(go.call, go, "get_DrawSelf")), tostring(col and safe(col.call, col, "get_Enabled")), table.concat(kids, ","))
    end
end
return #out .. " kickable props\n" .. table.concat(out, "\n")
