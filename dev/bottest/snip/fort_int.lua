-- fort_int.lua (dev): every "Interact..." component within FN_R m of FN_AT; FI_DO = index in the list: pressed as the game does (OnSuccessInteract / SetForceInteract by our player)
local o, all = {}, {}
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local A, R = FN_AT, FN_R or 6
for _, t in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("via.Transform")))) do pcall(function()
    local p = t:call("get_Position")
    if (p.x - A[1]) ^ 2 + (p.y - A[2]) ^ 2 + (p.z - A[3]) ^ 2 < R * R then
        local g = t:call("get_GameObject")
        for _, c in ipairs(coop8_elements(g:call("get_Components"))) do
            local td = c:get_type_definition()
            if td:get_full_name():find("^app%.Interact") and td:get_method("OnSuccessInteract") then
                local par, q = "", t for _ = 1, 3 do q = q and q:call("get_Parent") if q then par = par .. "<" .. q:call("get_GameObject"):call("get_Name") end end
                all[#all + 1] = { key = string.format("%s %s%s", td:get_name(), g:call("get_Name"), par), c = c,
                    l = string.format("at %.1f %.1f %.1f on=%s upd=%s draw=%s", p.x, p.y, p.z, tostring(c:call("get_Enabled")), tostring(g:call("get_UpdateSelf")), tostring(g:call("get_DrawSelf"))) }
            end
        end
    end
end) end
table.sort(all, function(a, b) return a.key < b.key end)
for i, a in ipairs(all) do o[#o + 1] = i .. " " .. a.key .. " " .. a.l end
if FI_DO and all[FI_DO] then local k = all[FI_DO].c FI_DO = nil o[#o + 1] = "pressed " .. tostring(pcall(k.call, k, "OnSuccessInteract", B.player())) end
return table.concat(o, "\n")
