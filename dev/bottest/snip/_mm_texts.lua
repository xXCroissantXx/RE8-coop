-- _mm_texts.lua (dev probe, Task 1): every via.gui.Text under the main menu's mainPanel (and its GUI root) with its
-- message, to find the help line. Read-only. Writes reframework/data/coop8_mm_texts.txt.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local m = scene:call("findComponents(System.Type)", sdk.typeof("app.GUIMainMenu")):get_elements()[1]
local out = {}
local function walk(ctrl, depth, path)
    local c = safe(ctrl.call, ctrl, "get_Child")
    while c and depth < 10 do
        local nm = safe(c.call, c, "get_Name") or "?"
        local tn = safe(function() return c:get_type_definition():get_full_name() end) or "?"
        if tn == "via.gui.Text" then
            out[#out + 1] = path .. "/" .. nm .. " msg=[" .. tostring(safe(c.call, c, "get_Message")) .. "] vis=" .. tostring(safe(c.call, c, "get_Visible"))
        end
        walk(c, depth + 1, path .. "/" .. nm)
        c = safe(c.call, c, "get_Next")
    end
end
local mp = m:call("get_mainPanel")
out[#out + 1] = "mainPanel: " .. tostring(mp and mp:call("get_Name"))
if mp then walk(mp, 0, "") end
-- the panel's root (the whole GUI) too
local root = mp
for _ = 1, 6 do local p = root and safe(root.call, root, "get_Parent") if p then root = p else break end end
out[#out + 1] = "root: " .. tostring(root and root:call("get_Name"))
if root and root ~= mp then walk(root, 0, "^") end
fs.write("coop8_mm_texts.txt", table.concat(out, "\n"))
return #out .. " lines"
