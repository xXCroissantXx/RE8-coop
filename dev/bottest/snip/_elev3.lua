-- _elev3.lua (dev only): "<root name@x,y,z>|<car x>|<car y>|<car z>|<dest>=<inner button's node>~<outer's>,..." per elevator here.
-- EV_DO = "<root key>\t<dest>\t<inner|outer>": that button pressed as the game does (SetForceInteract)
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local out, got = {}, "no such button"
local function node(g) local bt = g and g:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
    return bt and bt:call("getTreeCount") > 0 and tostring(bt:call("getCurrentNodeName", 0)) or "-" end
for _, c in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.PropsElevatorControllerParam"))) or {}) do pcall(function()
    local p = c:call("get_GameObject"):call("get_Transform"):call("get_Position")
    local key = string.format("%s@%.1f,%.1f,%.1f", c:call("get_GameObject"):call("get_Name"), p.x, p.y, p.z)
    local car = (c:get_field("ElvGameObject") or c:get_field("InnerDoorGameObject")):call("get_Transform"):call("get_Position")
    local u = {}
    for _, d in ipairs(coop8_elements(c:get_field("PropsElevatorDestRefUnitList"))) do
        local n, i, o = d:get_field("DestFsmName"), d:get_field("InnerSwitchInteractGameObject"), d:get_field("OuterSwitchInteractGameObject")
        u[#u + 1] = tostring(n) .. "=" .. node(i) .. "~" .. node(o)
        for w, g in pairs({ inner = i, outer = o }) do
            if EV_DO == key .. "\t" .. tostring(n) .. "\t" .. w and g then
                local l = g:call("getComponent(System.Type)", sdk.typeof("app.InteractCheckParam")):get_field("InteractObjectList")
                local ob = l:call("get_Item", 0):get_field("InteractObj")
                for _, k in ipairs(coop8_elements(ob:call("get_Components"))) do if k:get_type_definition():get_method("SetForceInteract") then
                    got = "pressed " .. tostring(pcall(k.call, k, "SetForceInteract", B.player())) break end end
            end
        end
    end
    out[#out + 1] = string.format("%s|%.2f|%.2f|%.2f|%s", key, car.x, car.y, car.z, table.concat(u, ","))
end) end
if EV_DO then EV_DO = nil return got end
table.sort(out) return table.concat(out, string.char(10))
