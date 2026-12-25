-- fort_near.lua (dev, read-only): everything with an interaction within FN_R m of FN_AT {x,y,z}: tree states, interact switches; then our player
local o = {}
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local A, R = FN_AT, FN_R or 6
local seen = {}
for _, tn in ipairs({ "app.InteractBase", "via.behaviortree.BehaviorTree" }) do
    for _, c in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof(tn)) or {}) or {}) do pcall(function()
        local g = c:call("get_GameObject")
        local p = g:call("get_Transform"):call("get_Position")
        if (p.x - A[1]) ^ 2 + (p.y - A[2]) ^ 2 + (p.z - A[3]) ^ 2 < R * R then
            local tdn = c:get_type_definition():get_name()
            local par = g:call("get_Transform"):call("get_Parent")
            local l = string.format("%s@%.1f,%.1f,%.1f <%s %s", g:call("get_Name"), p.x, p.y, p.z, par and par:call("get_GameObject"):call("get_Name") or "-", tdn)
            if tn:find("Tree") then l = l .. " [" .. tostring(c:call("getCurrentNodeName", 0)) .. "]"
            else l = l .. " on=" .. tostring(c:call("get_Enabled")) .. " upd=" .. tostring(g:call("get_UpdateSelf")) .. " draw=" .. tostring(g:call("get_DrawSelf")) end
            o[#o + 1] = l
        end
    end) end
end
table.sort(o)
local pl = B.player() local q = pl:call("get_Transform"):call("get_Position")
o[#o + 1] = string.format("me %.2f %.2f %.2f event=%s", q.x, q.y, q.z, tostring(coop8_event_running(os.clock())))
return table.concat(o, "\n")
