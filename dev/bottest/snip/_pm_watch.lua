-- _pm_watch.lua: for t_pm_pointer.py: PMP.rows gets "row under the pointer>selected row" each time both have stood still for 0.4 s
PMP = { rows = {} }
PMP_CLASS = PMP_CLASS or "app.GUIPauseMenu"            -- (t_mm_pointer.py: app.GUIMainMenu)
if not PMP_hooked then
    PMP_hooked = true
    local under, pm
    sdk.hook(sdk.find_type_definition(PMP_CLASS):get_method("updateInput"), function(a) if PMP then pm = sdk.to_managed_object(a[2]) under = nil end end, function(r)
        pcall(function()
            if not PMP then return end
            local sl = pm:call("get_scrollList")
            local k, now = tostring(under) .. ">" .. sl:call("get_SelectedIndex"), os.clock()
            if k ~= PMP.k then PMP.k, PMP.t, PMP.said = k, now, false end
            if under and not PMP.said and now - PMP.t > 0.4 then PMP.said = true PMP.rows[#PMP.rows + 1] = k end
        end)
        return r
    end)
    sdk.hook(sdk.find_type_definition("app.GUIMisc.MouseHitController"):get_method("update"), function() end, function(r)
        pcall(function()
            local u = PMP and pm and sdk.to_int64(r) ~= 0 and sdk.to_managed_object(r)
            local c = u and u:get_field("<control>k__BackingField")
            if not c then return end
            local at = {}
            for i, row in ipairs(coop8_elements(pm:call("get_scrollList"):call("get_Items"))) do at[row:get_address()] = i - 1 end
            for _ = 1, 6 do if c and not at[c:get_address()] then c = c:call("get_Parent") end end
            under = c and at[c:get_address()]
        end)
        return r
    end)
end
return "watching"
