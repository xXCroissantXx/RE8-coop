-- _scene_mesh.lua (dev probe): every mesh within SM_R m of the camera or of our player: object, its parent, drawn or not, its mesh, where. Hidden ones too.
local function s(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local cam = sdk.get_primary_camera() local cp = cam:call("get_WorldMatrix")[3]
local pl = B.player() local pp = pl and pl:call("get_Transform"):call("get_Position")
local out, R = { "cam " .. string.format("%.1f %.1f %.1f", cp.x, cp.y, cp.z) .. " scenes " .. table.concat(coop8_running_scene_names() or {}, ",") }, SM_R or 6
local list = scene:call("findComponents(System.Type)", sdk.typeof("via.render.Mesh")):get_elements()
for _, m in ipairs(list) do
    local go = s(m.call, m, "get_GameObject") local tr = go and s(go.call, go, "get_Transform") local p = tr and s(tr.call, tr, "get_Position")
    if p then
        local d = math.sqrt((p.x - cp.x) ^ 2 + (p.y - cp.y) ^ 2 + (p.z - cp.z) ^ 2)
        if pp then d = math.min(d, math.sqrt((p.x - pp.x) ^ 2 + (p.y - pp.y) ^ 2 + (p.z - pp.z) ^ 2)) end
        local n = tostring(s(go.call, go, "get_Name"))
        if d < R or n:find("em1060") or n:find("Hammer") or n:find("Arrow") then
            local par = s(tr.call, tr, "get_Parent") local pn = par and s(function() return par:call("get_GameObject"):call("get_Name") end)
            local h = s(m.call, m, "getMesh") local path = h and s(h.call, h, "ToString()")
            local f = s(function() return go:call("get_Folder"):call("get_Path") end)
            out[#out + 1] = string.format("%s < %s | draw=%s on=%s | %s | %.1f m at %.1f %.1f %.1f | %s", n, tostring(pn), tostring(s(go.call, go, "get_Draw")), tostring(s(m.call, m, "get_Enabled")),
                tostring(path):gsub("^.*%[(.-)%].*$", "%1"), d, p.x, p.y, p.z, tostring(f))
        end
    end
end
table.sort(out, function(a, b) if a:sub(1, 4) == "cam " then return b:sub(1, 4) ~= "cam " end if b:sub(1, 4) == "cam " then return false end return a < b end)
return table.concat(out, string.char(10))
