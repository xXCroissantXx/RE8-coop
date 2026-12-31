-- _labdoor_unlock.lua (dev only): the lab's number-lock door unlocked and left there, as in a real game by then (_labdoor_away takes it away, and
-- the baby then waits before the place for a door to open: bots 2026-12-30). -> what it was and is
local out = {}
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
for _, d in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.DoorBehavior"))) or {}) do
    local g = d:call("get_GameObject") local p = g:call("get_Transform"):call("get_Parent") local pn = p and p:call("get_GameObject"):call("get_Name") or ""
    if pn:find("LaboDoor") then
        local q = g:call("get_Transform"):call("get_Position")
        local function st() return string.format("state %s fix %s locked %s inner %s disabled %s drawn %s", tostring(d:get_field("DoorState")), tostring(d:get_field("FixDoorState")), tostring(d:call("IsLocked")), tostring(d:call("IsInnerLockDoor")), tostring(d:get_field("DisableDoor")), tostring(g:call("get_DrawSelf"))) end
        local was = st()
        local lk = d:get_field("DoorLock")
        pcall(d.call, d, "SetInnerLock", false, false, false)
        if lk then for _, f in ipairs(lk:get_type_definition():get_fields()) do if not f:is_static() then local v = f:get_data(lk) if type(v) ~= "userdata" then was = was .. " " .. f:get_name() .. "=" .. tostring(v) end end end end
        out[#out + 1] = string.format("%s/%s @%.1f,%.1f,%.1f was %s | now %s", pn, g:call("get_Name"), q.x, q.y, q.z, was, st())
    end
end
return #out > 0 and table.concat(out, string.char(10)) or "no lab door here"
