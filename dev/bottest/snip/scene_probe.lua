-- Read-only, during a scene: the running event work's plain fields, and where the baby (pl5000) is relative to
-- our player and to the friend's body.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local out = {}
local gem = B.find_all("app.GameEventManager")[1]
local list = gem and gem:get_field("_RunningEventWorkList")
local n = list and safe(list.call, list, "get_Count") or 0
out[#out + 1] = "running works=" .. tostring(n)
for i = 0, n - 1 do
    local w = list:call("get_Item", i)
    local s = {}
    for _, f in ipairs(w:get_type_definition():get_fields()) do
        if not f:is_static() then
            local v = safe(f.get_data, f, w)
            local ft = safe(function() return f:get_type():get_full_name() end) or ""
            if v ~= nil and type(v) ~= "userdata" then s[#s + 1] = f:get_name() .. "=" .. tostring(v)
            elseif v and ft == "System.String" then s[#s + 1] = f:get_name() .. "=" .. tostring(safe(v.call, v, "ToString")) end
        end
    end
    out[#out + 1] = "  work " .. table.concat(s, " ")
end
local me = B.player()
local mp = me:call("get_Transform"):call("get_Position")
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local function where(name)
    local go = safe(scene.call, scene, "findGameObject(System.String)", name)
    if not go then return name .. ": none" end
    local tr = go:call("get_Transform")
    local p = tr:call("get_Position")
    local par = safe(tr.call, tr, "get_Parent")
    local pgo = par and safe(par.call, par, "get_GameObject")
    return string.format("%s: %.2f %.2f %.2f (%.2f m from our player) parent=%s draw=%s", name, p.x, p.y, p.z,
        math.sqrt((p.x - mp.x) ^ 2 + (p.y - mp.y) ^ 2 + (p.z - mp.z) ^ 2), tostring(pgo and pgo:call("get_Name")), tostring(go:call("get_DrawSelf")))
end
out[#out + 1] = string.format("player: %.2f %.2f %.2f draw=%s", mp.x, mp.y, mp.z, tostring(me:call("get_DrawSelf")))
out[#out + 1] = where("pl5000")
out[#out + 1] = where("coop8_friend")
local mo = me:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
local l0 = mo and safe(mo.call, mo, "getLayer", 0)
out[#out + 1] = "player clip=" .. tostring(l0 and safe(l0.call, l0, "get_MotionID")) .. " bank=" .. tostring(l0 and safe(l0.call, l0, "get_MotionBankID")) .. " frame=" .. tostring(l0 and safe(l0.call, l0, "get_Frame"))
return table.concat(out, "\n")
