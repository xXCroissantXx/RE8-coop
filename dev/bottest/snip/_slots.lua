-- _slots.lua (dev only): every place loaded now that takes an item (app.ItemUseCheckParam): SLOT_PAT (name pattern) narrows it.
-- S <name@x,y,z> | parents | tree state | item -> state, ... | nodes that open the bag | progress of what it counts on
-- SLOT_PRESS = "<name@x,y,z>": our player presses it (the game's OnSuccessInteract on what its InteractCheckParam names)
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local function each(list, f) for i = 0, (list and safe(list.call, list, "get_Count") or 0) - 1 do local u = safe(list.call, list, "get_Item", i) if u then pcall(f, u, i) end end end
local function comp(g, t) return safe(g.call, g, "getComponent(System.Type)", sdk.typeof(t)) end
local out = {}  -- (SLOT_PAT stays set in the game between runs)
for _, p in ipairs(coop8_elements(scene:call("findComponents(System.Type)", sdk.typeof("app.ItemUseCheckParam"))) or {}) do pcall(function()
    local g = p:call("get_GameObject") local n, t = g:call("get_Name"), g:call("get_Transform") local q = t:call("get_Position")
    local id = string.format("%s@%.1f,%.1f,%.1f", n:gsub("%s", "_"), q.x, q.y, q.z)
    local up, path = t, {}
    for _ = 1, 4 do up = up and safe(up.call, up, "get_Parent") if not up then break end path[#path + 1] = up:call("get_GameObject"):call("get_Name") end
    if SLOT_PAT and not (id .. "<" .. table.concat(path, "<")):find(SLOT_PAT) then return end
    local items = {}
    each(safe(p.get_field, p, "ItemUseCheckList"), function(u)
        each(safe(u.get_field, u, "SuccessList"), function(s)
            local sp = s:get_field("FsmStateParam") local st = "?"
            if sp then for _, f in ipairs(sp:get_type_definition():get_fields()) do if f:get_name():find("Name") then local v = f:get_data(sp) if v ~= nil and tostring(v) ~= "" then st = tostring(v) end end end end
            items[#items + 1] = tostring(s:get_field("ItemIDHash")) .. "->" .. st
        end)
    end)
    local bt, st, opens = comp(g, "via.behaviortree.BehaviorTree"), "-", {}
    if bt and (safe(bt.call, bt, "getTreeCount") or 0) > 0 then
        st = tostring(safe(bt.call, bt, "getCurrentNodeName", 0))
        for _, nd in ipairs(safe(function() return bt:get_tree(0):get_tree_object():get_nodes() end) or {}) do
            for _, a in ipairs(safe(function() return nd:get_actions() end) or {}) do
                if a:get_type_definition():get_full_name():find("ItemUseCheck") then opens[#opens + 1] = nd:get_full_name() end
            end
        end
    end
    local prog = {}
    for _, tn in ipairs({ "PropsProgressAdd", "PropsProgressSet", "PropsProgressCheck" }) do
        local pp = comp(g, "app." .. tn .. "Param")
        each(pp and safe(pp.get_field, pp, tn .. "ObjectList"), function(u)
            local tg = safe(u.get_field, u, "PropsGimmickProgressGameObject")
            local pc = tg and comp(tg, "app.PropsConfigure") local s = pc and safe(pc.call, pc, "get_status")
            prog[#prog + 1] = tn:sub(14) .. ":" .. tostring(tg and tg:call("get_Name")) .. "=" .. tostring(s and s:get_field("GimmickProgress"))
        end)
    end
    if SLOT_PRESS == id then
        SLOT_PRESS = nil
        local ip = comp(g, "app.InteractCheckParam")
        each(ip and safe(ip.get_field, ip, "InteractObjectList"), function(u)
            for _, f in ipairs(u:get_type_definition():get_fields()) do
                local v = safe(f.get_data, f, u)
                local ig = type(v) == "userdata" and safe(function() return v:get_type_definition():get_full_name() end) == "via.GameObject" and v
                local ic = ig and comp(ig, "app.InteractNormal")
                if ic and not out.pressed then out.pressed = true out[#out + 1] = "pressed " .. ig:call("get_Name") .. " " .. tostring(pcall(ic.call, ic, "OnSuccessInteract", B.player())) end
            end
        end)
        if not out.pressed then out[#out + 1] = "nothing to press on " .. id end
    end
    out[#out + 1] = string.format("S %s | %s | %s | %s | %s | %s | upd=%s", id, table.concat(path, "<"), st, table.concat(items, ","), table.concat(opens, ","), table.concat(prog, ","), tostring(g:call("get_Update")))
end) end
return table.concat(out, "\n")
