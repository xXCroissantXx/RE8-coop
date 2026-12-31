-- _floor.lua (dev only): everything a ray straight down goes through, from 1.3 m over our player's feet to 1 m under, at our player's place and 2.4 m round it: name, layer, mask, user data
local o = {} local function s(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ph, pt = sdk.get_native_singleton("via.physics.System"), sdk.find_type_definition("via.physics.System")
local q, r = sdk.create_instance("via.physics.CastRayQuery", true), sdk.create_instance("via.physics.CastRayResult", true)
local m = B.player():call("get_Transform"):call("get_Position") o[1] = string.format("me %.2f,%.2f,%.2f", m.x, m.y, m.z)
for _, d in ipairs({ { 0, 0 }, { 2.4, 0 }, { -2.4, 0 }, { 0, 2.4 }, { 0, -2.4 } }) do
    q:call("setRay(via.vec3, via.vec3)", Vector3f.new(m.x + d[1], m.y + 1.3, m.z + d[2]), Vector3f.new(m.x + d[1], m.y - 1.0, m.z + d[2])) q:call("clearOptions") q:call("enableAllHits") r:call("clear")
    sdk.call_native_func(ph, pt, "castRay(via.physics.CastRayQuery, via.physics.CastRayResult)", q, r)
    for i = 0, math.min(r:call("get_NumContactPoints"), 30) - 1 do local c = r:call("getContactCollidable(System.UInt32)", i) local cp = r:call("getContactPoint(System.UInt32)", i):get_field("Position") local f = s(c.call, c, "get_FilterInfo")
        local g = c:call("get_GameObject") local p = g:call("get_Transform"):call("get_Parent") local fo = s(function() return g:call("get_Folder"):call("get_Path") end)
        if g:call("get_Name") ~= "pl1000" then o[#o + 1] = string.format("%+.1f,%+.1f y %.2f %s%s layer %s mask %s group %s in %s", d[1], d[2], cp.y, g:call("get_Name"), p and "<" .. p:call("get_GameObject"):call("get_Name") or "", tostring(f and f:call("get_Layer")), tostring(f and f:call("get_MaskBits")), tostring(f and f:call("get_Group")), tostring(fo)) end end
end
return table.concat(o, string.char(10)):sub(1, 7000)
