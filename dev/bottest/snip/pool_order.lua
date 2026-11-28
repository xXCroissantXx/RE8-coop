-- pool_order.lua (dev only, read-only): methods of the concrete order / activate-order types behind a pool slot.
local out = {}
local function p(s) out[#out + 1] = tostring(s) end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local pool = scene:call("findGameObject(System.String)", "em1240Pool"):call("getComponent(System.Type)", sdk.typeof("app.SpawnInstancePool"))
local s = pool:get_field("SpawnInstanceList"):call("get_Item", 0)
local seen = {}
for _, o in ipairs({ s:call("get_order"), s:call("get_activeOrder") }) do
    local td = o:get_type_definition()
    while td and not seen[td:get_full_name()] do
        seen[td:get_full_name()] = true
        local ms = {}
        for _, m in ipairs(td:get_methods()) do
            local ps = {}
            for _, pt in ipairs(m:get_param_types() or {}) do ps[#ps + 1] = pt:get_name() end
            ms[#ms + 1] = m:get_name() .. "(" .. table.concat(ps, ",") .. ")"
        end
        p(td:get_full_name() .. ": " .. table.concat(ms, " "))
        td = td:get_parent_type()
        if td and td:get_full_name():find("^System%.") then break end
    end
end
return table.concat(out, "\n")
