-- Read-only: the chapter's route. Every behaviour tree that advances a story flow (action app.AdvanceProgressiveNumber):
-- flow, node it belongs to, tree name, what it waits for (actions / conditions before the advance), and where its
-- trigger zone is (the object's colliders). Written to coop8_route.txt as tab-separated lines.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local rows = {}
local zones = {}
local function zone(go, lmo)
    local best
    local cl = lmo and safe(lmo.get_field, lmo, "CollidersList")
    local n = cl and safe(cl.call, cl, "get_Count") or 0
    for i = 0, n - 1 do
        local col = safe(cl.call, cl, "get_Item", i)
        local cgo = col and safe(col.call, col, "get_GameObject")
        local nc = col and safe(col.call, col, "get_NumColliders") or 0
        for j = 0, nc - 1 do
            local c = safe(col.call, col, "getColliders", j)
            local sh = c and (safe(c.call, c, "get_TransformedShape") or safe(c.call, c, "get_Shape"))
            local bb = sh and safe(sh.call, sh, "get_BoundingAabb")
            if bb then
                local mn, mx = bb.minpos, bb.maxpos
                if mn and mx then best = string.format("%.2f %.2f %.2f size %.1f %.1f %.1f", (mn.x + mx.x) / 2, (mn.y + mx.y) / 2, (mn.z + mx.z) / 2, mx.x - mn.x, mx.y - mn.y, mx.z - mn.z) end
            end
            if best then break end
        end
        if not best and cgo then local p = safe(function() return cgo:call("get_Transform"):call("get_Position") end)
            if p then best = string.format("%.2f %.2f %.2f obj", p.x, p.y, p.z) end end
        if best then break end
    end
    return best or "-"
end
for _, bt in ipairs(B.find_all("via.behaviortree.BehaviorTree")) do
    local go = bt:call("get_GameObject")
    local tree = safe(function() return bt:get_tree(0):get_tree_object() end)
    local adv, waits = false, {}
    for _, n in ipairs(tree and tree:get_nodes() or {}) do
        local acts = safe(function() return n:get_actions() end) or {}
        if #acts == 0 then acts = safe(function() return n:get_unloaded_actions() end) or {} end
        for _, a in ipairs(acts) do
            local tn = a:get_type_definition():get_full_name():gsub("^app%.", "")
            if tn == "AdvanceProgressiveNumber" then adv = true elseif not adv then waits[#waits + 1] = tn end
        end
    end
    if not adv then
        -- any other tree of a story step that has a trigger zone: where a player would have to walk for that step
        local lmo = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("app.LevelFlowManagedObject"))
        local z = lmo and zone(go, lmo) or "-"
        if z ~= "-" then
            local fo = safe(go.call, go, "get_Folder")
            local flow = tostring(fo and safe(fo.call, fo, "get_Name") or "?"):match("^(.-)_%d+$") or "?"
            zones[#zones + 1] = string.format("Z	%s	%s	%s	%s	%s", flow, tostring(lmo:get_field("_ActiveNo")), go:call("get_Name"), table.concat(waits, ","), z)
        end
    end
    if adv then
        local lmo = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("app.LevelFlowManagedObject"))
        local comps = {}
        for _, c in ipairs(safe(function() return go:call("get_Components"):get_elements() end) or {}) do
            local tn = c:get_type_definition():get_full_name()
            if tn:find("^app%.") and tn ~= "app.LevelFlowManagedObject" then comps[#comps + 1] = (tn:gsub("^app%.", "")) end
        end
        local fo = safe(go.call, go, "get_Folder")
        local flow = tostring(fo and safe(fo.call, fo, "get_Name") or "?"):match("^(.-)_%d+$") or "?"
        rows[#rows + 1] = string.format("%s\t%s\t%s\t%s\t%s\t%s\t%s", flow, tostring(lmo and lmo:get_field("_ActiveNo")), go:call("get_Name"),
            tostring(safe(bt.call, bt, "getCurrentNodeName", 0)), table.concat(waits, ","), table.concat(comps, ","), zone(go, lmo))
    end
end
table.sort(rows, function(a, b)
    local fa, na = a:match("^(%S+)\t(%-?%d+)") local fb, nb = b:match("^(%S+)\t(%-?%d+)")
    if fa ~= fb then return tostring(fa) < tostring(fb) end
    return (tonumber(na) or 0) < (tonumber(nb) or 0)
end)
fs.write("coop8_route.txt", table.concat(rows, "\n") .. "\n" .. table.concat(zones, "\n") .. "\n")
return #rows .. " advancing trees"
