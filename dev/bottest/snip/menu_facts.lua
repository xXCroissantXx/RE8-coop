-- menu_facts.lua (dev only): what the game's main / pause menu list is made of, and which methods run when a line
-- is chosen. Read-only except for logging pre-hooks (never skip). Writes reframework/data/coop8_menu_facts.txt;
-- the hooks append "CALL <type>.<method> sel=<index>" lines to the same file's log (MF.log).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
MF = MF or { log = {}, hooked = {} }
local out = {}
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local function first(tn)
    local arr = safe(scene.call, scene, "findComponents(System.Type)", sdk.typeof(tn))
    return arr and (safe(arr.get_elements, arr) or {})[1]
end
local function tname(o) return safe(function() return o:get_type_definition():get_full_name() end) or "?" end

local function tree(ctrl, depth, path)
    local c = safe(ctrl.call, ctrl, "get_Child")
    while c and depth < 6 do
        local nm = safe(c.call, c, "get_Name") or "?"
        local p = path .. "/" .. nm
        local tn = tname(c)
        local extra = ""
        if tn == "via.gui.Text" then extra = " msg=[" .. tostring(safe(c.call, c, "get_Message")) .. "]" end
        out[#out + 1] = string.rep("  ", depth + 2) .. p .. " (" .. tn .. ") vis=" .. tostring(safe(c.call, c, "get_Visible")) .. extra
        tree(c, depth + 1, p)
        c = safe(c.call, c, "get_Next")
    end
end

for _, tn in ipairs({ "app.GUIMainMenu", "app.GUIPauseMenu" }) do
    local m = first(tn)
    if m then
        out[#out + 1] = "== " .. tn
        local sl = m:call("get_scrollList")
        out[#out + 1] = string.format("  ItemCount=%s ItemMax=%s Selected=%s Cursor=%s Loop=%s MouseSelectType=%s InputType=%s",
            tostring(safe(sl.call, sl, "get_ItemCount")), tostring(safe(sl.call, sl, "get_ItemMax")), tostring(safe(sl.call, sl, "get_SelectedIndex")),
            tostring(safe(sl.call, sl, "get_CursorIndex")), tostring(safe(sl.call, sl, "get_Loop")), tostring(safe(sl.call, sl, "get_MouseSelectType")),
            tostring(safe(sl.call, sl, "get_InputType")))
        local its = safe(sl.call, sl, "get_Items")
        for i, e in ipairs(its and safe(its.get_elements, its) or {}) do
            out[#out + 1] = string.format("  item[%d] %s (%s) vis=%s", i - 1, tostring(safe(e.call, e, "get_Name")), tname(e), tostring(safe(e.call, e, "get_Visible")))
            tree(e, 0, "")
        end
        local mp = m:call("get_mainPanel")
        out[#out + 1] = "  mainPanel tree (Text only):"
        local function texts(ctrl, depth, path)
            local c = safe(ctrl.call, ctrl, "get_Child")
            while c and depth < 8 do
                local nm = safe(c.call, c, "get_Name") or "?"
                if tname(c) == "via.gui.Text" then out[#out + 1] = "    " .. path .. "/" .. nm .. " msg=[" .. tostring(safe(c.call, c, "get_Message")) .. "] vis=" .. tostring(safe(c.call, c, "get_Visible")) end
                texts(c, depth + 1, path .. "/" .. nm)
                c = safe(c.call, c, "get_Next")
            end
        end
        if mp then texts(mp, 0, "") end
        -- logging pre-hooks (once per method)
        local td = sdk.find_type_definition(tn)
        for _, mt in ipairs(td:get_methods()) do
            local n = mt:get_name()
            local key = tn .. "." .. n
            if (n == "updateInput" or n == "scrollListSelectionChanged" or n:match("^on%u")) and not MF.hooked[key] and n ~= "onLateUpdate" then
                MF.hooked[key] = true
                pcall(sdk.hook, mt, function(args)
                    pcall(function()
                        if n == "updateInput" then
                            MF.ui_n = (MF.ui_n or 0) + 1
                            return
                        end
                        local o = sdk.to_managed_object(args[2])
                        local s = o and o:call("get_scrollList")
                        MF.log[#MF.log + 1] = string.format("%.2f CALL %s sel=%s", os.clock(), key, tostring(s and s:call("get_SelectedIndex")))
                        fs.write("coop8_menu_facts_log.txt", table.concat(MF.log, "\n"))
                    end)
                end, nil)
            end
        end
    end
end
fs.write("coop8_menu_facts.txt", table.concat(out, "\n"))
return #out .. " lines; hooks " .. (function() local c = 0 for _ in pairs(MF.hooked) do c = c + 1 end return c end)()
