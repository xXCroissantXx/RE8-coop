-- dev only, read-only: our own third-person face's four eyelid joints' local positions sampled each frame for
-- LS_SECS s (default 12): per joint the most-seen position (open, rounded to 0.5 mm) and the one farthest from it
-- (closed), and how many separate times it went past half way (blinks)
local root = sdk.get_managed_singleton("app.PropsManager"):get_field("<Player>k__BackingField")
local tr
local ch = root:call("get_Transform"):call("get_Child")
while ch do local g = ch:call("get_GameObject") if g:call("get_Name") == "Face" then tr = ch end ch = ch:call("get_Next") end
local names = { "L_UpperEyelid", "R_UpperEyelid", "L_LowerEyelid", "R_LowerEyelid" }
local js = {}
for _, n in ipairs(names) do js[#js + 1] = { name = n, j = tr:call("getJointByName", n), s = {} } end
local ME = { t0 = os.clock() }
LS = ME
re.on_frame(function()
    if LS ~= ME or ME.result then return end
    for _, e in ipairs(js) do
        local p = e.j:call("get_LocalPosition")
        e.s[#e.s + 1] = { p.x, p.y, p.z, os.clock() - ME.t0 }
    end
    if os.clock() - ME.t0 > (LS_SECS or 12) then
        local o = {}
        for _, e in ipairs(js) do
            local cnt, best, bk = {}, 0, nil
            for _, s in ipairs(e.s) do
                local k = string.format("%.4f,%.4f,%.4f", math.floor(s[1] / 0.0005 + 0.5) * 0.0005, math.floor(s[2] / 0.0005 + 0.5) * 0.0005, math.floor(s[3] / 0.0005 + 0.5) * 0.0005)
                cnt[k] = (cnt[k] or 0) + 1
                if cnt[k] > best then best, bk = cnt[k], k end
            end
            local ox, oy, oz = bk:match("([^,]+),([^,]+),([^,]+)")
            ox, oy, oz = tonumber(ox), tonumber(oy), tonumber(oz)
            local far, fs = -1, nil
            for _, s in ipairs(e.s) do
                local d = math.sqrt((s[1] - ox) ^ 2 + (s[2] - oy) ^ 2 + (s[3] - oz) ^ 2)
                if d > far then far, fs = d, s end
            end
            local blinks, over = 0, false
            for _, s in ipairs(e.s) do
                local d = math.sqrt((s[1] - ox) ^ 2 + (s[2] - oy) ^ 2 + (s[3] - oz) ^ 2)
                if d > far / 2 and not over then blinks = blinks + 1 end
                over = d > far / 2
            end
            o[#o + 1] = string.format("%s open %.4f %.4f %.4f closed %.4f %.4f %.4f (%.4f m, at %.1f s) blinks %d", e.name, ox, oy, oz, fs[1], fs[2], fs[3], far, fs[4], blinks)
        end
        ME.result = table.concat(o, "\n")
    end
end)
return "sampling"
