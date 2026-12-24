-- what stands within HM_R metres of the camera: every mesh's object, drawn or not, and whether it moves (dev probe)
local R = HM_R or 7
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local cam = sdk.get_primary_camera()
local cp = cam:call("get_GameObject"):call("get_Transform"):call("get_Position")
local out = {}
for _, m in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("via.render.Mesh")))) do
    pcall(function()
        local go = m:call("get_GameObject") local tr = go:call("get_Transform") local p = tr:call("get_Position")
        local d = math.sqrt((p.x - cp.x) ^ 2 + (p.y - cp.y) ^ 2 + (p.z - cp.z) ^ 2)
        if d < R then
            local mo = go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
            local fr = "-"
            if mo then local l = mo:call("getLayer", 0) if l then fr = string.format("%s/%.0f of %.0f", tostring(l:call("get_MotionID")), l:call("get_Frame"), l:call("get_EndFrame")) end end
            local pa = tr:call("get_Parent") local pn = pa and pa:call("get_GameObject"):call("get_Name") or "-"
            out[#out + 1] = string.format("%s <%s> draw=%s self=%s mesh=%s d=%.1f y=%.1f clip %s", go:call("get_Name"), pn, tostring(go:call("get_Draw")), tostring(go:call("get_DrawSelf")), tostring(m:call("get_Enabled")), d, p.y, fr)
        end
    end)
end
table.sort(out)
return string.format("scenes [%s] cam %.1f %.1f %.1f, %d objects", table.concat(coop8_running_scene_names() or {}, ","), cp.x, cp.y, cp.z, #out) .. string.char(10) .. table.concat(out, string.char(10))
