-- _press.lua (dev only): trees that wait for a press or an item in their OWN game, not a story node's nor an examine marker's.
-- PR_DO nil: "<name@x,y,z>\t<node>\t<kind>\t<parents>" each; PR_DO = "<name@x,y,z>": that one pressed as the game does (SetForceInteract)
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local out, seen = {}, {}
for _, t in ipairs({ "app.ItemUseCheckParam", "app.InteractCheckParam" }) do
    for _, c in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof(t))) or {}) do pcall(function()
        local g = c:call("get_GameObject") local n = g:call("get_Name")
        local p = g:call("get_Transform"):call("get_Position")
        if n:lower():find("insight") or n:find("Narrative") or (p.x == 0 and p.z == 0) then return end
        local key = string.format("%s@%.1f,%.1f,%.1f", n:gsub("%s", "_"), p.x, p.y, p.z)
        local bt = g:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
        local par, q = "", g:call("get_Transform") for _ = 1, 3 do q = q and q:call("get_Parent") if q then par = par .. "<" .. q:call("get_GameObject"):call("get_Name") end end
        if not seen[key] then seen[key] = true
            out[#out + 1] = key .. "\t" .. tostring(bt and bt:call("getCurrentNodeName", 0)) .. "\t" .. (t:find("ItemUse") and "item" or "press") .. "\t" .. par end
        if PR_DO == key and t:find("InteractCheck") then
            local l = c:get_field("InteractObjectList")
            local o = l and l:call("get_Count") > 0 and l:call("get_Item", 0):get_field("InteractObj")
            local got = "no object"
            for _, k in ipairs(o and coop8_elements(o:call("get_Components")) or {}) do if k:get_type_definition():get_full_name():find("^app%.Interact") and k:get_type_definition():get_method("SetForceInteract") then
                got = k:get_type_definition():get_full_name() .. " " .. tostring(pcall(k.call, k, "SetForceInteract", B.player())) break end end
            PR_GOT = got
        end
    end) end
end
if PR_DO then return tostring(PR_GOT) end
table.sort(out) return table.concat(out, string.char(10))
