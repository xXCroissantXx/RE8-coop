-- cc_trg.lua (dev, read-only): the objects that can ask for a chapter change here: every loaded InGameChapterJumpTrg /
-- RequestChapterJumpActionParam, with its components, its settings, and whether it is drawn and updated
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local out, seen = { "chapter " .. tostring(coop8_current_chapter()) }, {}
for _, tn in ipairs({ "app.RequestChapterJumpActionParam", "app.InGameChapterJumpTrg" }) do
    for _, c in ipairs(coop8_elements(scene:call("findComponents(System.Type)", sdk.typeof(tn)))) do
        local g = c:call("get_GameObject")
        local key = g:get_address()
        if not seen[key] then
            seen[key] = true
            local p = g:call("get_Transform"):call("get_Position")
            out[#out + 1] = string.format("%s at %.2f %.2f %.2f in %s draw %s update %s", g:call("get_Name"), p.x, p.y, p.z,
                tostring(g:call("get_Folder"):call("get_Path")), tostring(g:call("get_DrawSelf")), tostring(g:call("get_UpdateSelf")))
            for _, k in ipairs(coop8_elements(g:call("get_Components"))) do
                local td, fs_ = k:get_type_definition(), {}
                for _, f in ipairs(td:get_fields()) do
                    if not f:is_static() and #fs_ < 24 then
                        local ok, v = pcall(f.get_data, f, k)
                        if ok and type(v) ~= "userdata" then fs_[#fs_ + 1] = f:get_name() .. "=" .. tostring(v) end
                    end
                end
                out[#out + 1] = "   " .. td:get_full_name() .. " " .. table.concat(fs_, " ")
                if td:get_full_name():find("^via.behaviortree") or td:get_full_name():find("Fsm") then
                    pcall(function()
                        for _, n in ipairs(k:get_tree(0):get_tree_object():get_nodes()) do
                            local a = {}
                            for _, x in ipairs(n:get_actions()) do a[#a + 1] = x:get_type_definition():get_full_name() end
                            for _, x in ipairs(n:get_unloaded_actions()) do a[#a + 1] = "(u)" .. x:get_type_definition():get_full_name() end
                            local cs = {}
                            for _, x in ipairs(n:get_conditions()) do cs[#cs + 1] = x and x:get_type_definition():get_full_name() or "-" end
                            out[#out + 1] = "      node " .. n:get_full_name() .. " actions " .. table.concat(a, ",") .. " conditions " .. table.concat(cs, ",")
                        end
                        out[#out + 1] = "      now in " .. tostring(k:call("getCurrentNodeName", 0))
                    end)
                end
                if td:get_full_name() == "via.physics.Colliders" then
                    pcall(function()
                        for i = 0, k:call("getCollidersCount") - 1 do
                            local s = k:call("getColliders(System.UInt32)", i):call("get_Shape")
                            local b = s:call("get_BoundingAabb")
                            out[#out + 1] = string.format("      %s  %.1f %.1f %.1f .. %.1f %.1f %.1f", s:get_type_definition():get_full_name(),
                                b.minpos.x, b.minpos.y, b.minpos.z, b.maxpos.x, b.maxpos.y, b.maxpos.z)
                        end
                    end)
                end
            end
        end
    end
end
return table.concat(out, "\n")
