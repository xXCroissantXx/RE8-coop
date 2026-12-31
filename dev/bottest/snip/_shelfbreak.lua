-- _shelfbreak.lua (dev only): breaks the shelf SH (start of its id) in this game with its own order, as a lycan's blow leaves it. With SH_LOOK: only says how it stands
local o = {} local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local name, x, z = SH:match("^(.-)@([-%d.]+),?[-%d.]*,?([-%d.]*)")
for _, c in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.PropsConfigure"))) or {}) do
    local g = c:call("get_GameObject") local p = g:call("get_Transform"):call("get_Position")
    if g:call("get_Name") == name and math.abs(p.x - tonumber(x)) < 3 then
        local st, bt = c:call("get_status"), g:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
        if not SH_LOOK then c:call("get_order"):call("PropsBreakSet", true, true, false, false) end
        o[#o + 1] = string.format("broken=%s node=%s at %.1f,%.1f,%.1f draw=%s", tostring(st:get_field("Broken")), tostring(bt and bt:call("getCurrentNodeName", 0)), p.x, p.y, p.z, tostring(g:call("get_DrawSelf"))) end end
return table.concat(o, " | ")
