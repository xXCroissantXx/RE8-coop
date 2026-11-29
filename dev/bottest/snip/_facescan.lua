-- dev only, read-only: over FS_SECS s (default 12), every joint of a face: how far its local position and rotation
-- swing from where they started; the top movers (what a blink / expression moves). FS_WHO = "player" (our own
-- third-person face) or "ghost" (the friend's body's face part)
local root, want = sdk.get_managed_singleton("app.PropsManager"):get_field("<Player>k__BackingField"), "Face"
if FS_WHO == "ghost" then root, want = coop8_ghost_body(), "coop8_friend_Face" end
local tr
local ch = root:call("get_Transform"):call("get_Child")
while ch do local g = ch:call("get_GameObject") if g:call("get_Name") == want then tr = ch end ch = ch:call("get_Next") end
if not tr then return "no face" end
local js = {}
for _, j in ipairs(tr:call("get_Joints"):get_elements()) do
    local p, q = j:call("get_LocalPosition"), j:call("get_LocalRotation")
    js[#js + 1] = { j = j, name = j:call("get_Name"), p0 = p, q0 = q, dp = 0, dq = 0 }
end
local ME = { t0 = os.clock() }
FS = ME
re.on_frame(function()
    if FS ~= ME or ME.result then return end
    for _, e in ipairs(js) do
        local p, q = e.j:call("get_LocalPosition"), e.j:call("get_LocalRotation")
        local dp = math.sqrt((p.x - e.p0.x) ^ 2 + (p.y - e.p0.y) ^ 2 + (p.z - e.p0.z) ^ 2)
        local dq = 2 * math.acos(math.min(1, math.abs(q.w * e.q0.w + q.x * e.q0.x + q.y * e.q0.y + q.z * e.q0.z)))
        if dp > e.dp then e.dp = dp end
        if dq > e.dq then e.dq = dq end
    end
    if os.clock() - ME.t0 > (FS_SECS or 12) then
        table.sort(js, function(a, b) return (a.dq + a.dp * 50) > (b.dq + b.dp * 50) end)
        local o = {}
        for i = 1, 12 do o[#o + 1] = string.format("%s rot %.3f pos %.4f", js[i].name, js[i].dq, js[i].dp) end
        ME.result = table.concat(o, " | ")
    end
end)
return "scanning " .. #js .. " joints"
