-- dev only, read-only: the friend's body: where its head joint is from its hips, in the body's own frame
-- (side = +X right, up = +Y, fwd = +Z), and the bend's current pitch. Read after drawing (the bend is applied then).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local root = coop8_ghost_body()
local tr = root:call("get_Transform")
local function jp(name) local j = tr:call("getJointByName", name) return j and j:call("get_Position") end
local head = jp("Head_0") or jp("Head") or jp("Neck_1")
local hip = jp("Hip") or jp("Spine_0")
local q = tr:call("get_Rotation")
local inv = Quaternion.new(q.w, -q.x, -q.y, -q.z)
local d = inv * Vector3f.new(head.x - hip.x, head.y - hip.y, head.z - hip.z)
local b = coop8_ghost_bend_state and coop8_ghost_bend_state()
return string.format("head from hips: side %.3f up %.3f fwd %.3f (bend pitch %.2f, joints %s)", d.x, d.y, d.z, b and b.pitch or 0, tostring(b and b.list and #b.list))
