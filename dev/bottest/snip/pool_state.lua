-- pool_state.lua (dev only, read-only): the em1240 (lycan) spawn pool's 8 slots, and with POOL_METHODS = true the
-- methods of the pool and slot types.
local out = {}
local function p(s) out[#out + 1] = tostring(s) end
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local go = scene:call("findGameObject(System.String)", POOL_NAME or "em1240Pool")
if not go then return "no pool object" end
local pool = go:call("getComponent(System.Type)", sdk.typeof("app.SpawnInstancePool"))
p("pool " .. tostring(pool))
if POOL_METHODS then
    for _, tn in ipairs({ "app.SpawnInstancePool", "app.SpawnInstancePool.SpawnInstance" }) do
        local td = sdk.find_type_definition(tn)
        if td then
            local ms = {}
            for _, m in ipairs(td:get_methods()) do
                local ps = {}
                for _, pt in ipairs(m:get_param_types() or {}) do ps[#ps + 1] = pt:get_name() end
                ms[#ms + 1] = m:get_name() .. "(" .. table.concat(ps, ",") .. ")->" .. (m:get_return_type() and m:get_return_type():get_name() or "?")
            end
            p(tn .. ": " .. table.concat(ms, " "))
            local fs = {}
            for _, f in ipairs(td:get_fields()) do fs[#fs + 1] = f:get_name() end
            p("  fields: " .. table.concat(fs, " "))
        else p("no type " .. tn) end
    end
end
local list = pool:get_field("SpawnInstanceList")
local n = list and list:call("get_Count") or 0
for i = 0, n - 1 do
    local s = list:call("get_Item", i)
    local inst = safe(s.call, s, "get_instance")
    local ig = inst and (safe(inst.call, inst, "get_GameObject") or inst)
    local name, pos, upd, drw = "-", "-", "-", "-"
    if ig and ig.call then
        name = safe(ig.call, ig, "get_Name") or "?"
        upd = tostring(safe(ig.call, ig, "get_UpdateSelf"))
        drw = tostring(safe(ig.call, ig, "get_DrawSelf"))
        local t = safe(ig.call, ig, "get_Transform")
        local v = t and safe(t.call, t, "get_Position")
        if v then pos = string.format("%.1f %.1f %.1f", v.x, v.y, v.z) end
    end
    p(string.format("[%d] mark=%s order=%s act=%s %s upd=%s draw=%s at %s | %s", i, tostring(safe(s.call, s, "get_useMark")),
        tostring(safe(s.call, s, "get_order")), tostring(safe(s.call, s, "get_activeOrder")), name, upd, drw, pos, tostring(s:get_field("LatestRequester")) .. " owner=" .. tostring(s:get_field("RequestOwner"))))
end
return table.concat(out, "\n")
