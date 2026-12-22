-- _lookat.lua (dev probe): turn this copy's camera toward LOOKAT = {x, y, z} until LOOKAT_STOP = true.
-- The rotation's +Z is forward. Third person (PlayerCameraTPS): set_cameraRotation every frame, as bot_fight.lua aims.
-- First person (PlayerUpdaterFPS): set_cameraRotation is overwritten each frame and setRotation every frame keeps the
-- body from following the camera (the friend then saw our body facing away, 2026-11-30): so the body is turned to the
-- target (MoveController.warp) and the camera set with setRotation only while it is more than 3 degrees off.
-- (v3: one hook; an older copy's hook, if loaded, is stopped by moving the target to LOOKAT_AT.)
if LOOKAT then LOOKAT_AT = LOOKAT LOOKAT = nil LOOKAT_TURNED = nil end
if not _G.LOOKAT_HOOKED3 then
    _G.LOOKAT_HOOKED2 = true                     -- the v2 hook (if loaded) reads LOOKAT_AT too: stop it
    _G.LOOKAT_HOOKED3 = true
    re.on_frame(function()
        local L = _G.LOOKAT_AT3
        if not L then return end
        pcall(function()
            local go = B.player()
            local u, fps
            for _, c in ipairs(go:call("get_Components"):get_elements()) do
                local n = c:get_type_definition():get_full_name()
                if n:find("^app.PlayerUpdater") then u = c fps = n:find("FPS") ~= nil end
            end
            local tr = go:call("get_Transform")
            local me = tr:call("get_Position")
            local dx, dy, dz = L[1] - me.x, L[2] - (me.y + 1.5), L[3] - me.z
            local h = math.max(0.1, math.sqrt(dx * dx + dz * dz))
            local th, ph = math.atan(dx, dz), -math.atan(dy, h)
            local qy = Quaternion.new(math.cos(th / 2), 0, math.sin(th / 2), 0)
            local qx = Quaternion.new(math.cos(ph / 2), math.sin(ph / 2), 0, 0)
            local cam = u:call("get_playerCamera")
            if not fps then cam:call("set_cameraRotation", qy * qx) return end
            if not LOOKAT_TURNED then
                LOOKAT_TURNED = true
                local mc = go:call("getComponent(System.Type)", sdk.typeof("app.MoveController"))
                mc:call("warp(via.vec3, via.Quaternion)", me, qy)
            end
            local f = sdk.get_primary_camera():call("get_GameObject"):call("get_Transform"):call("get_Rotation") * Vector3f.new(0, 0, -1)
            local n = math.sqrt(dx * dx + dy * dy + dz * dz)
            if (f.x * dx + f.y * dy + f.z * dz) / n < math.cos(math.rad(3)) then cam:call("setRotation", qy * qx) end
        end)
    end)
end
LOOKAT_AT3 = LOOKAT_AT LOOKAT_AT = nil
if LOOKAT_STOP then LOOKAT_AT3 = nil LOOKAT_STOP = nil end
return "looking at " .. (LOOKAT_AT3 and string.format("%.1f,%.1f,%.1f", LOOKAT_AT3[1], LOOKAT_AT3[2], LOOKAT_AT3[3]) or "nothing")
