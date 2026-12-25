-- fort_flask.lua (dev): Heisenberg's flask in the fort (SpawnInfo_GeekBodyDonation_Body_001): where, there or taken, what pressing it needs; FF_TAKE = true: our player takes it
local o = {}
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
for _, t in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("via.Transform")))) do pcall(function()
    local g = t:call("get_GameObject")
    if g:call("get_Name"):find("GeekBodyDonation") then
        local p, cs = t:call("get_Position"), {}
        for _, c in ipairs(coop8_elements(g:call("get_Components"))) do cs[#cs + 1] = c:get_type_definition():get_name() end
        o[#o + 1] = string.format("%s @%.1f,%.1f,%.1f upd=%s draw=%s %s", g:call("get_Name"), p.x, p.y, p.z, tostring(g:call("get_UpdateSelf")), tostring(g:call("get_DrawSelf")), table.concat(cs, ","))
        if FF_TAKE then for _, c in ipairs(coop8_elements(g:call("get_Components"))) do local td = c:get_type_definition()
            if td:get_method("SetForceInteract") then o[#o + 1] = "take " .. td:get_name() .. " " .. tostring(pcall(c.call, c, "SetForceInteract", B.player())) end end end
    end
end) end
FF_TAKE = nil
return #o > 0 and table.concat(o, "\n") or "none"
