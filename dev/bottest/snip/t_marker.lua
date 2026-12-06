-- t_marker.lua (dev test): the friend marker (coop8_marker.lua, v0.5, 2026-11-30), in a bot in play with its friend
-- linked. Where the friend's body stands is stood in for (coop8_ghost_where replaced while it runs). The marker is only
-- ever over their head while they're on the screen (owner: "stationary above the friends head instead of constantly
-- taking up space on a persons screen"):
--   M1 the setting Off hides it ("off"); On, in play and linked, nothing hides it;
--   M2 the friend right beside us: no marker; 3 m ahead with the setting on Always: a marker; 3 m ahead and down: a
--      "down" marker;
--   M3 30 m straight ahead of the camera: on the screen, about 30 m away, over the middle;
--   M4 30 m behind the camera: no marker (nothing at the screen's edges any more);
--   M5 30 m to the camera's left, off the screen: no marker;
--   M6 the name: the friend's character when it isn't Ethan and no session or Steam name is known (not printed: a real
--      run could show a Steam name);
--   M7 the chevron's colour by health; M8 the place on the game's map (a stood-in map screen).
if not (coop8_marker_place and coop8_marker_hidden_why and coop8_marker_name) then return "FAIL: no marker functions" end
if not (coop8_friend_pos and coop8_friend_pos(os.clock())) then return "SKIP setup: the friend isn't linked" end
local bad, notes = {}, {}
local now = os.clock()
local real = { where = coop8_ghost_where, show = coop8_marker_show, down = coop8_revive and coop8_revive.friend_down,
    look = coop8_ghost_friend_look, session = coop8_session_fake, always = coop8_marker_always }
local size = imgui and imgui.get_display_size and imgui.get_display_size()          -- (world_to_screen's pixels)
local W, H = size and size.x or 1920, size and size.y or 1080
notes[#notes + 1] = string.format("screen %dx%d", W, H)
local ok, err = pcall(function()
    coop8_marker_show = false
    if coop8_marker_hidden_why(now) ~= "off" then bad[#bad + 1] = "M1 Off: " .. tostring(coop8_marker_hidden_why(now)) end
    coop8_marker_show = true
    local why = coop8_marker_hidden_why(now)
    if why ~= nil then bad[#bad + 1] = "M1 On: hidden (" .. why .. ")" end
    -- our place and the camera
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local me = pm:get_field("<Player>k__BackingField"):call("get_Transform"):call("get_Position")
    local ct = sdk.get_primary_camera():call("get_GameObject"):call("get_Transform")
    local cp, cr = ct:call("get_Position"), ct:call("get_Rotation")
    local function cam_dir(x, y, z) return cr * Vector3f.new(x, y, z) end
    local function stand(at) coop8_ghost_where = function() return { x = at.x, y = at.y, z = at.z }, nil end end
    local fwd = cam_dir(0, 0, -1)
    local flat = math.sqrt(fwd.x * fwd.x + fwd.z * fwd.z)
    -- along the camera's look, the head there, so it is on the screen whatever the pitch (3 m ahead on the ground
    -- went under the screen's bottom edge with bot B's first-person camera 34 degrees up, 2026-12-05)
    local function ahead_by(m) return Vector3f.new(cp.x + fwd.x * m, cp.y + fwd.y * m - 1.95, cp.z + fwd.z * m) end
    -- M2 beside us; 3 m ahead with Always; 3 m ahead and down
    stand(me)
    if coop8_marker_place(now, W, H) ~= nil then bad[#bad + 1] = "M2 a marker with the friend beside us" end
    stand(ahead_by(3))
    if coop8_marker_place(now, W, H) ~= nil then bad[#bad + 1] = "M2 a marker 3 m ahead (When far)" end
    coop8_marker_always = true
    if coop8_marker_place(now, W, H) == nil then bad[#bad + 1] = "M2 no marker 3 m ahead with Always" end
    coop8_marker_always = real.always
    if coop8_revive then
        coop8_revive.friend_down = true
        local p = coop8_marker_place(now, W, H)
        if not (p and p.down) then bad[#bad + 1] = "M2 no 'down' marker 3 m ahead" end
        coop8_revive.friend_down = real.down
    end
    -- M3 ahead: 30 m along the camera's look, its head there (on the ground under a level look put it under the
    -- screen's bottom edge when the camera was tilted: bot B's first-person camera looked 25 degrees up, 2026-12-05)
    stand(Vector3f.new(cp.x + fwd.x * 30, cp.y + fwd.y * 30 - 1.95, cp.z + fwd.z * 30))
    local p = coop8_marker_place(now, W, H)
    if not p then bad[#bad + 1] = "M3 ahead: none"
    else
        if math.abs(p.dist - 30) > 3 then bad[#bad + 1] = string.format("M3 distance %.1f", p.dist) end
        if math.abs(p.x - W / 2) > W * 0.1 then bad[#bad + 1] = string.format("M3 x %.0f", p.x) end
        notes[#notes + 1] = string.format("ahead: %.0f,%.0f %.0f m", p.x, p.y, p.dist)
    end
    -- M4 behind, M5 to the left: nothing
    stand(Vector3f.new(cp.x - fwd.x / flat * 30, me.y, cp.z - fwd.z / flat * 30))
    if coop8_marker_place(now, W, H) ~= nil then bad[#bad + 1] = "M4 a marker for a friend behind us" end
    local left = cam_dir(-1, 0, 0)
    local lf = math.sqrt(left.x * left.x + left.z * left.z)
    stand(Vector3f.new(cp.x + left.x / lf * 30, me.y, cp.z + left.z / lf * 30))
    if coop8_marker_place(now, W, H) ~= nil then bad[#bad + 1] = "M5 a marker for a friend off the screen" end
    -- M7 the chevron's colour by health: off-white, amber under 60 percent, red under 30 and when down
    if coop8_marker_tint then
        local t = coop8_marker_tint
        local white, amber, red = t(1.0, false, now), t(0.5, false, now), t(0.2, false, now)
        if not (white ~= amber and amber ~= red and white ~= red and t(nil, false, now) == white) then bad[#bad + 1] = "M7 tints" end
        if (t(1.0, true, now) & 0xFFFFFF) ~= (red & 0xFFFFFF) then bad[#bad + 1] = "M7 down isn't red" end
    else bad[#bad + 1] = "M7 no tint function" end
    -- M8 on the game's map (stood-in map screen: our icon at the layout's middle, zoom 2, the map data's 3.2): 10 m east
    -- of us 64 px right, 10 m +z 64 px down, 1 km off pulled in to the map's frame
    if coop8_marker_map_place then
        local icon = { call = function(_, n) if n == "get_GlobalPosition" then return Vector3f.new(960, 540, 0) end if n == "get_Visible" then return true end end }
        local wd = { call = function(_, n) if n == "get_areaMapBaseScale" then return 3.2 end end }
        local map = { call = function(_, n) if n == "get_playerIconPanel" then return icon end if n == "get_worldMoveScale" then return 2.0 end if n == "get_worldData" then return wd end end }
        coop8_ghost_where = function() return nil, nil end
        local us = Vector3f.new(100, 0, 200)
        local e = coop8_marker_map_place(map, { px = 110, py = 0, pz = 200, qx = 0, qy = 0, qz = 0, qw = 1 }, us)
        local s = coop8_marker_map_place(map, { px = 100, py = 0, pz = 210, qx = 0, qy = 0, qz = 0, qw = 1 }, us)
        local far = coop8_marker_map_place(map, { px = 1100, py = 0, pz = 200, qx = 0, qy = 0, qz = 0, qw = 1 }, us)
        if not (e and math.abs(e.x - 1024) < 0.01 and math.abs(e.y - 540) < 0.01 and not e.edge) then bad[#bad + 1] = "M8 east: " .. (e and string.format("%.1f,%.1f", e.x, e.y) or "nil") end
        if not (s and math.abs(s.x - 960) < 0.01 and math.abs(s.y - 604) < 0.01) then bad[#bad + 1] = "M8 +z: " .. (s and string.format("%.1f,%.1f", s.x, s.y) or "nil") end
        if not (far and far.edge and far.x <= 1620 and far.x > 1500 and math.abs(far.y - 540) < 0.01) then bad[#bad + 1] = "M8 far: " .. (far and string.format("%.1f,%.1f %s", far.x, far.y, tostring(far.edge)) or "nil") end
        if s and not (math.abs(s.hx) < 1e-6 and math.abs(s.hy - 1) < 1e-6) then bad[#bad + 1] = "M8 facing" end
    else bad[#bad + 1] = "M8 no map function" end
    -- M6 the name (compared, never printed)
    coop8_session_fake = { state = "none", type = "-", lobby = "-", owner = "-", owner_name = "-", peer = "-", peer_name = "-", members = 0, error = "-" }
    coop8_ghost_friend_look = function() return "chris_coat" end
    local name = coop8_marker_name(now + 100)
    local st = "\n" .. (fs.read("coopnet_status.txt") or "")
    if not st:find("\nmode=steam", 1, true) then
        if name ~= (coop8_look_by_key("chris_coat").name) then bad[#bad + 1] = "M6 the character's name wasn't used" end
        notes[#notes + 1] = "name: the character's"
    else notes[#notes + 1] = "name: a Steam link (not checked)" end
end)
coop8_ghost_where, coop8_marker_show, coop8_ghost_friend_look, coop8_session_fake, coop8_marker_always =
    real.where, real.show, real.look, real.session, real.always
if coop8_revive then coop8_revive.friend_down = real.down end
if not ok then return "FAIL error: " .. tostring(err) end
return (#bad == 0 and "PASS " or "FAIL ") .. table.concat(notes, " | ") .. (#bad > 0 and (" | problems: " .. table.concat(bad, "; ")) or "")
