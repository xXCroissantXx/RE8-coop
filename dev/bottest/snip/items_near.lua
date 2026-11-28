local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local me = B.player():call("get_Transform"):call("get_Position")
local rows = {}
for _, c in ipairs(B.find_all("app.InteractItemGet")) do
    local go = c:call("get_GameObject")
    local p = go:call("get_Transform"):call("get_Position")
    if math.abs(p.x) + math.abs(p.y) + math.abs(p.z) > 0.5 then
        local d = math.sqrt((p.x - me.x) ^ 2 + (p.y - me.y) ^ 2 + (p.z - me.z) ^ 2)
        local f = safe(go.call, go, "get_Folder")
        local par = safe(function() return go:call("get_Transform"):call("get_Parent"):call("get_GameObject"):call("get_Name") end)
        local comps = {}
        local arr = safe(function() return go:call("get_Components"):get_elements() end) or {}
        for _, k in ipairs(arr) do comps[#comps + 1] = (k:get_type_definition():get_full_name():gsub("^app%.", "")) end
        rows[#rows + 1] = { d, string.format("%6.1f m %s (%.2f %.2f %.2f) draw=%s parent=%s folder=%s [%s]", d, go:call("get_Name"), p.x, p.y, p.z,
            tostring(go:call("get_DrawSelf")), tostring(par), tostring(f and f:call("get_Path")):gsub(".*ChapterTPS/", ""), table.concat(comps, ",")) }
    end
end
table.sort(rows, function(a, b) return a[1] < b[1] end)
local out = { #rows .. " placed pickups" }
for i = 1, math.min(#rows, 25) do out[#out + 1] = rows[i][2] end
return table.concat(out, "\n")
