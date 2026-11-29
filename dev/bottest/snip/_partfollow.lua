-- dev only, read-only: does each part of the friend's body (face, hair...) carry the same Head joint rotation as the
-- body itself? (the head look / aim bend turn the body's joints late in the frame) - angle between them per part
local root = coop8_ghost_body()
local rtr = root:call("get_Transform")
local rh = rtr:call("getJointByName", "Head")
local q0 = rh:call("get_Rotation")
local o = {}
local ch = rtr:call("get_Child")
while ch do
    local g = ch:call("get_GameObject")
    local j = ch:call("getJointByName", "Head")
    if j then
        local q = j:call("get_Rotation")
        local dot = math.abs(q.w * q0.w + q.x * q0.x + q.y * q0.y + q.z * q0.z)
        o[#o + 1] = string.format("%s %.3f rad", g:call("get_Name"), 2 * math.acos(math.min(1, dot)))
    end
    ch = ch:call("get_Next")
end
return "Head off the body's: " .. table.concat(o, ", ")
