-- _treesat.lua (dev only): TA = {x,y,z,r}: the state trees round a place, wherever our player is: <name@place<parent | trees' nodes | update>, sorted by name (to compare two games)
local a = TA local o = {} local s = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
for _, t in ipairs(coop8_elements(s:call("findComponents(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))) or {}) do pcall(function() local go = t:call("get_GameObject") local q = go:call("get_Transform"):call("get_Position")
    if (q.x - a[1]) ^ 2 + (q.y - a[2]) ^ 2 + (q.z - a[3]) ^ 2 > a[4] * a[4] then return end
    local par, n = go:call("get_Transform"):call("get_Parent"), {} for i = 0, t:call("getTreeCount") - 1 do n[#n + 1] = tostring(t:call("getCurrentNodeName", i)) end
    o[#o + 1] = string.format("%s@%.1f,%.1f,%.1f<%s | %s | u=%s", go:call("get_Name"), q.x, q.y, q.z, par and par:call("get_GameObject"):call("get_Name") or "-", table.concat(n, ","), tostring(go:call("get_Update"))) end) end
table.sort(o) return table.concat(o, "\n")
