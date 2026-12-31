-- _crawl.lua (dev only): our player goes to CRAWL_TO = {x,y,z} at CRAWL_V m/s, a little every frame (the zones see it pass their edges), keeping its height and pose
CRAWL_GO = CRAWL_TO
if not CRAWL_HOOKED then CRAWL_HOOKED = true
    local last
    re.on_pre_application_entry("LateUpdateBehavior", function() pcall(function()
        local now = os.clock() local dt = last and now - last or 0 last = now
        if not CRAWL_GO then return end
        local t = B.player():call("get_Transform") local p = t:call("get_Position") local x, y, z = table.unpack(CRAWL_GO)
        local dx, dy, dz = x - p.x, y - p.y, z - p.z local d = math.sqrt(dx * dx + dz * dz)
        if d < 0.03 then CRAWL_GO = nil return end
        local s = math.min(1, (CRAWL_V or 0.6) * math.min(dt, 0.05) / d)
        t:call("set_Position", Vector3f.new(p.x + dx * s, p.y, p.z + dz * s))
        B.player():call("getComponent(System.Type)", sdk.typeof("via.physics.CharacterController")):call("warp")
    end) end)
end
return "crawl"
