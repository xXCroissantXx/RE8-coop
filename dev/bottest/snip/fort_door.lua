-- fort_door.lua (dev): the stronghold's scripted double door: its logic's state, each leaf's angle / lock, our player; FD_PUSH = "Front" / "Back": pushed the game's way from that side
local o = {}
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local door = sc:call("findGameObject(System.String)", "sm81_119_CastleDoor_00_DoubleDoor_Open")
if not door then return "no door" end
for _, c in ipairs(coop8_elements(door:call("get_Components"))) do
    if c:get_type_definition():get_full_name() == "via.behaviortree.BehaviorTree" then o[#o + 1] = "logic=" .. tostring(safe(c.call, c, "getCurrentNodeName", 0)) end
end
local pushed
local function walk(tr, path)
    local ch = tr:call("get_Child")
    while ch do
        local g = ch:call("get_GameObject")
        local n = g:call("get_Name")
        for _, c in ipairs(coop8_elements(g:call("get_Components"))) do
            local tn = c:get_type_definition():get_name()
            if tn == "DoorBehavior" then o[#o + 1] = string.format("%s=%.0f/%s", n, safe(c.call, c, "get_NowAngle") or -1, safe(c.call, c, "IsLocked") and "locked" or "free") end
            if tn == "InteractDoor" and FD_PUSH and not pushed and n:find(FD_PUSH) then pushed = path .. n .. " " .. tostring(pcall(c.call, c, "StartInteractDoor", B.player())) end
            if tn == "InteractDoor" and FD_LIST then o[#o + 1] = "[" .. path .. n .. "]" end
        end
        walk(ch, path .. n .. "/")
        ch = ch:call("get_Next")
    end
end
walk(door:call("get_Transform"), "")
FD_PUSH = nil
local p, m = B.player():call("get_Transform"):call("get_Position"), B.player():call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
o[#o + 1] = string.format("me=%.1f,%.1f,%.1f jacked=%s", p.x, p.y, p.z, tostring(m:call("getLayer", 0):call("get_Jacked")))
if pushed then o[#o + 1] = "pushed " .. pushed end
return table.concat(o, " ")
