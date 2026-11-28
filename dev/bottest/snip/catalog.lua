-- Read-only: write a catalog of the loaded chapter to coop8_catalog.txt: story scenes, item pickups (with the
-- pickup's plain settings), breakable boxes, enemies, objectives (with their text), doors, other interactables.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local msg_get = sdk.find_type_definition("via.gui.message"):get_method("get(System.Guid)")
local L = {}
local function pos(go) local p = safe(function() return go:call("get_Transform"):call("get_Position") end) return p and string.format("%.1f %.1f %.1f", p.x, p.y, p.z) or "?" end
local function plain(o, want)
    local s = {}
    if not o then return "" end
    local td = o:get_type_definition()
    for _, f in ipairs(td:get_fields()) do
        if not f:is_static() then
            local v = safe(f.get_data, f, o)
            local ft = safe(function() return f:get_type():get_full_name() end) or ""
            local n = f:get_name():gsub("<(.-)>k__BackingField", "%1")
            if ft == "System.Guid" then local t = safe(msg_get.call, msg_get, nil, v) if t and t ~= "" then s[#s + 1] = n .. '="' .. tostring(t):gsub("[\r\n]+", " ") .. '"' end
            elseif v ~= nil and type(v) ~= "userdata" and (not want or n:find(want)) then s[#s + 1] = n .. "=" .. tostring(v)
            elseif v and ft == "System.String" then s[#s + 1] = n .. "=" .. tostring(safe(v.call, v, "ToString")) end
        end
    end
    return table.concat(s, " ")
end
local function folder_of(go) local f = safe(go.call, go, "get_Folder") local p = f and safe(f.call, f, "get_Path") or "" return (p:match("ChapterTPS/(.*)") or p) end
local function section(title, tn, fmt)
    local list = B.find_all(tn)
    L[#L + 1] = "## " .. title .. " (" .. tn .. "): " .. #list
    local rows = {}
    for _, c in ipairs(list) do rows[#rows + 1] = fmt(c, c:call("get_GameObject")) end
    table.sort(rows)
    for _, r in ipairs(rows) do L[#L + 1] = r end
end
L[#L + 1] = "# catalog " .. B.state()
section("story scenes", "app.GameEventSetting", function(c, go) return tostring(go:call("get_Name")) .. "\t" .. folder_of(go) .. "\t" .. plain(c, "Cut") end)
section("objectives", "app.Objective", function(c, go) return tostring(go:call("get_Name")) .. "\t" .. pos(go) .. "\t" .. plain(c) end)
section("item pickups", "app.ItemGetConfigure", function(c, go) return tostring(go:call("get_Name")) .. "\t" .. pos(go) .. "\t" .. folder_of(go) .. "\t" .. plain(c) end)
section("breakable item boxes", "app.PropsBreakItemBoxParam", function(c, go) return tostring(go:call("get_Name")) .. "\t" .. pos(go) .. "\t" .. plain(c) end)
section("enemies", "app.EnemyUpdater", function(c, go) return tostring(go:call("get_Name")) .. "\t" .. pos(go) .. "\tdraw=" .. tostring(safe(go.call, go, "get_DrawSelf")) .. "\t" .. folder_of(go) end)
section("enemy spawners", "app.EnemyGenerateController", function(c, go) return tostring(go:call("get_Name")) .. "\t" .. pos(go) .. "\t" .. folder_of(go) end)
section("props", "app.PropsUpdater", function(c, go) return tostring(go:call("get_Name")) .. "\t" .. pos(go) .. "\t" .. folder_of(go) end)
section("doors", "app.DoorBehavior", function(c, go) return tostring(go:call("get_Name")) .. "\t" .. pos(go) .. "\tstate=" .. tostring(safe(c.get_field, c, "DoorState")) .. " key=" .. tostring(safe(c.get_field, c, "DoorUnlockKeyHash")) end)
section("door state setters", "app.DoorStateSetParam", function(c, go) return tostring(go:call("get_Name")) .. "\t" .. folder_of(go) .. "\t" .. plain(c) end)
section("interactables", "app.InteractNormal", function(c, go) return tostring(go:call("get_Name")) .. "\t" .. pos(go) .. "\t" .. folder_of(go) end)
section("files", "app.InteractFile", function(c, go) return tostring(go:call("get_Name")) .. "\t" .. pos(go) .. "\t" .. plain(c) end)
fs.write("coop8_catalog.txt", table.concat(L, "\n") .. "\n")
return #L .. " lines written"
