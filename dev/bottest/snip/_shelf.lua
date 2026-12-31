-- _shelf.lua (dev only): SH = part of an id (sm83_219_Shelf_00_MoveBreak@-25.9): every tree of the pushed shelf (its nodes too with SH_N), its success flag, its interactions
local o = {} local function s(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
for _, c in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.PropsConfigure")))) do
    local go = c:call("get_GameObject") local p = go:call("get_Transform"):call("get_Position")
    local id = string.format("%s@%.1f,%.1f,%.1f", go:call("get_Name"), p.x, p.y, p.z)
    if id:find(SH, 1, true) then
        o[#o + 1] = id .. " upd=" .. tostring(go:call("get_Update")) .. " ok=" .. tostring(c:call("get_status"):get_field("GimmickSuccess"))
        for _, k in ipairs(coop8_elements(go:call("get_Components"))) do local t = k:get_type_definition():get_full_name()
            if t == "via.behaviortree.BehaviorTree" or t == "via.motion.MotionFsm2" then for i = 0, (s(k.call, k, "getTreeCount") or 0) - 1 do
                o[#o + 1] = "  " .. t:match("[^.]+$") .. " " .. i .. ": " .. tostring(s(k.call, k, "getCurrentNodeName", i))
                if SH_N then local l = {} for _, nd in ipairs(s(function() return k:get_tree(i):get_tree_object():get_nodes() end) or {}) do local a = {} for _, x in ipairs(s(nd.get_actions, nd) or {}) do a[#a + 1] = s(function() return x:get_type_definition():get_name() end) or "?" end l[#l + 1] = nd:get_name() .. "[" .. table.concat(a, ",") .. "]" end o[#o + 1] = "    " .. table.concat(l, " ") end
            end end
        end
        local function kids(tr, d) local ch = s(tr.call, tr, "get_Child") while ch and d < 4 do local g = ch:call("get_GameObject")
            if g:call("get_Name"):find("Interact") then local l = {} for _, k in ipairs(coop8_elements(g:call("get_Components"))) do local t = k:get_type_definition():get_name() if t:find("^Interact") then l[#l + 1] = t .. " en=" .. tostring(s(k.call, k, "get_Enabled")) end end
                o[#o + 1] = "  " .. g:call("get_Name") .. " upd=" .. tostring(g:call("get_UpdateSelf")) .. " draw=" .. tostring(g:call("get_DrawSelf")) .. " " .. table.concat(l, ",") end
            kids(ch, d + 1) ch = s(ch.call, ch, "get_Next") end end
        kids(go:call("get_Transform"), 0)
    end
end
return table.concat(o, "\n")
