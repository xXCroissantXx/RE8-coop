-- title_trace.lua (dev): is the title screen made? (2026-12-16: twice in ~150 trips to the main menu it never was: MainMenuFlow had
-- asked for it, Rno 4, its handle had no driver.) Notes every request for it, and what opens and closes it. TT.log (the last 60)
TT = TT or {} TT.log = {}
if not TT.hooked then
    TT.hooked = true
    local TITLE, td = 3389251085, sdk.find_type_definition("app.GUIManager")
    for _, m in ipairs(td:get_methods()) do
        if m:get_name() == "createGUI" and m:get_num_params() == 2 then
            sdk.hook(m, function(args)
                local st = thread.get_hook_storage()
                st.title = (sdk.to_int64(args[3]) & 0xffffffff) == TITLE
                if st.title then
                    local g = sdk.get_managed_singleton("app.GUIManager")
                    local _, r = pcall(g.call, g, "isRestrain", TITLE)
                    local _, n = pcall(function() return g:get_field("<restrains>k__BackingField"):call("get_Count") end)
                    local id = "none"
                    pcall(function() local L = g:get_field("<guiHandles>k__BackingField") for i = 0, L:call("get_Count") - 1 do local h = L:call("get_Item", i)
                        if (h:get_field("<aliasHash>k__BackingField") & 0xffffffff) == TITLE then id = string.format("%x driver %s valid %s", h:get_address(), tostring(h:get_field("<driver>k__BackingField") ~= nil), tostring(h:call("isValid"))) end end end)
                    TT.log[#TT.log + 1] = string.format("%.2f title asked for: restrained %s, %s restrains, there already: %s", os.clock(), tostring(r), tostring(n), id)
                end
            end, function(r)
                if thread.get_hook_storage().title then
                    local _, d = pcall(function() return sdk.to_managed_object(r):get_field("<driver>k__BackingField") ~= nil end)
                    TT.log[#TT.log + 1] = string.format("%.2f   made at once: %s", os.clock(), tostring(d))
                end
                return r
            end)
        end
    end
end
-- and what is called on it after that (its own steps every frame left out: each name once in a row, with a count)
if not TT.hooked2 then
    TT.hooked2 = true
    local last
    local function note(what)
        if what:find("mainStateFinished") or what:find("b__86") then return end        -- (code it shares with other types)
        if what == last then return end
        last = what
        TT.log[#TT.log + 1] = string.format("%.2f %s", os.clock(), what)
        if #TT.log > 60 then table.remove(TT.log, 1) end
    end
    TT.note = note
    for _, tn in ipairs({ "app.GUITitle", "app.MainMenuFlow" }) do
        for _, m in ipairs(sdk.find_type_definition(tn):get_methods()) do
            local name = m:get_name()
            if not name:find("^[gs]et_") and not name:find("^%.") and not name:lower():find("update") and name ~= "main" and not m:is_static() then
                pcall(sdk.hook, m, function() note(tn:sub(5) .. "." .. name) end, function(r) return r end)
            end
        end
    end
    local seen = {}
    for _, tn in ipairs({ "app.GUIDriver", "app.GUIHandle", "app.GUIManager", "app.SceneTransitionManager" }) do
        for _, m in ipairs(sdk.find_type_definition(tn):get_methods()) do
            local name = m:get_name()
            if ({ requestDestroy = 1, suicide = 1, hide = 1, show = 1, onDestroy = 1, clear = 1, suicideGUI = 1, forceSuicideGUI = 1, hideGUI = 1, enterSceneTransition = 1,
                  enterSystemFlow = 1, leaveSystemFlow = 1, leaveInGame = 1, requestMainMenuJump = 1 })[name] then
                seen[#seen + 1] = tn:sub(5) .. "." .. name .. "/" .. m:get_num_params()
                pcall(sdk.hook, m, function(args)
                    local who, skip = "", false
                    pcall(function() local o = sdk.to_managed_object(args[2]) local t = o:get_type_definition():get_full_name() who = " " .. t
                        if tn == "app.GUIDriver" and t ~= "app.GUITitle" then skip = true end
                        if tn == "app.GUIHandle" and (o:get_field("<aliasHash>k__BackingField") & 0xffffffff) ~= 3389251085 then skip = true end end)
                    if name:find("GUI$") then local h = sdk.to_int64(args[3]) & 0xffffffff who = " " .. h skip = h ~= 3389251085 end
                    if not skip then note(tn:sub(5) .. "." .. name .. who) end
                end, function(r) return r end)
            end
        end
    end
    TT.seen = table.concat(seen, " ")
end
return "ready " .. TT.seen
