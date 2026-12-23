-- _slotrec.lua (dev only): item slots and keyed doors with a save record of their own: kind, name@place, node, has an event, saved state's hash.
-- SLOT_END = "event" / "door": the first untouched one of that kind is ended here on a friend's word (its event line, through the handlers)
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local BT, SV = sdk.typeof("via.behaviortree.BehaviorTree"), sdk.typeof("app.PropsBehaviorTreeSave")
local o, seen = {}, {}
for _, c in ipairs(coop8_elements(sc:call("findComponents(System.Type)", SV))) do pcall(function()
    local g = c:call("get_GameObject") local bt = g:call("getComponent(System.Type)", BT)
    if not bt or bt:call("getTreeCount") == 0 then return end
    local slot = g:call("getComponent(System.Type)", sdk.typeof("app.ItemUseCheckParam")) ~= nil
    local n = g:call("get_Name")
    if not (slot or n:find("KeyOpen")) then return end
    local p, ev = g:call("get_Transform"):call("get_Position"), g:call("getComponent(System.Type)", sdk.typeof("app.InteractEventSetParam")) ~= nil
    local par = g:call("get_Transform"):call("get_Parent")
    local l = c:call("GetSaveSection"):get_field("TreeInfo")
    o[#o + 1] = string.format("%s %s<%s@%.1f,%.1f,%.1f %s ev=%s %x", slot and "slot" or "door", n, par and par:call("get_GameObject"):call("get_Name") or "-", p.x, p.y, p.z,
        tostring(bt:call("getCurrentNodeName", 0)):gsub(" ", "_"), tostring(ev), l:call("get_Count") > 0 and l:call("get_Item", 0):get_field("StateNameHash") or 0)
end) end
table.sort(o)
return table.concat(o, "\n")
