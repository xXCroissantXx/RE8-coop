-- t_ghost_close.lua (dev test, ~4 s; the friend's body shown here): the friend's body is hidden while it is too close to
-- see - within 0.5 m of our body (across, on the same floor) or of our camera - and drawn again a step away, past
-- 0.8 m (owner 2026-12-05: crawling under the cabinet together, the two characters overlapped). Its held and back items
-- follow it (they're drawn with coop8_ghost_body()'s shown flag). It keeps being placed and animated while hidden.
-- 1. the rule, coop8_ghost_too_close(C, me, cam, fx, fy, fz), on made-up positions;
-- 2. live: with coop8_test_close_near (the friend counts as close within that many metres) the shown body hides,
--    and shows again once the override is gone.
if not coop8_ghost_too_close then return "FAIL coop8_ghost_too_close missing" end
local notes, bad = {}, {}
local function case(name, want, C, me, cam, f)
    local got = coop8_ghost_too_close(C, me, cam, f[1], f[2], f[3])
    if got ~= want then bad[#bad + 1] = name .. " (" .. tostring(got) .. ")" end
end
local ME_AT, CAM_FP, CAM_FAR = { x = 0, y = 0, z = 0 }, { x = 0, y = 1.6, z = 0 }, { x = 0, y = 1.6, z = -9 }
case("0.3 m across, same floor: close", true, {}, ME_AT, CAM_FAR, { 0.3, 0, 0 })
case("0.65 m across, shown: not close yet", false, {}, ME_AT, CAM_FAR, { 0.65, 0, 0 })
local C = {}
coop8_ghost_too_close(C, ME_AT, CAM_FAR, 0.3, 0, 0)
case("0.65 m across after hiding: still close (a step away first)", true, C, ME_AT, CAM_FAR, { 0.65, 0, 0 })
case("then 0.9 m across: shown again", false, C, ME_AT, CAM_FAR, { 0.9, 0, 0 })
case("0.2 m across, a floor below (-3 m): not close", false, {}, ME_AT, CAM_FAR, { 0.2, -3, 0 })
case("our body far, the camera 0.3 m from the friend's chest: close", true, {}, { x = 0, y = 0, z = 5 },
    { x = 0.3, y = 1.2, z = -2 }, { 0, 0, -2 })
case("first-person camera 0.4 m from a crawling friend's back (low): close", true, {}, { x = 0, y = 0, z = 0.9 },
    { x = 0, y = 0.5, z = 0.4 }, { 0, 0, 0 })
case("camera 0.6 m over the top of the friend's body: not close", false, {},
    { x = 3, y = 0, z = 0 }, { x = 0, y = 1.7 + 0.6, z = 0 }, { 0, 0, 0 })
case("no positions read: not close", false, {}, nil, nil, { 0, 0, 0 })
if #bad > 0 then return "FAIL rule: " .. table.concat(bad, "; ") end
notes[#notes + 1] = "rule: 9 cases"

local _, shown = coop8_ghost_body()
if not shown then return "SKIP rule PASS (9 cases); the friend's body isn't shown here (live part not run)" end
local ME = { t0 = os.clock(), phase = "near" }
do
    local p, f = sdk.get_managed_singleton("app.PropsManager"):get_field("<Player>k__BackingField"):call("get_Transform"):call("get_Position"), coop8_friend_pos(os.clock(), 1)
    ME.d0 = f and math.sqrt((f.px - p.x) ^ 2 + (f.pz - p.z) ^ 2)
end
TGC2 = ME
coop8_test_close_near = 1000.0
local function finish(ok, text)
    coop8_test_close_near = nil
    ME.result = (ok and "PASS " or "FAIL ") .. table.concat(notes, "; ") .. "; " .. text
end
re.on_frame(function()
    if TGC2 ~= ME or ME.result then return end
    local now = os.clock()
    local _, on = coop8_ghost_body()
    if ME.phase == "near" and now - ME.t0 > 1.0 then
        if on then return finish(false, "counted as close for 1 s: still drawn") end
        notes[#notes + 1] = "close: hidden"
        coop8_test_close_near = nil
        ME.phase, ME.t1 = "away", now
    elseif ME.phase == "away" and now - ME.t1 > 1.0 then
        if not on then
            local p = sdk.get_managed_singleton("app.PropsManager"):get_field("<Player>k__BackingField"):call("get_Transform"):call("get_Position")
            local c = sdk.get_primary_camera():call("get_GameObject"):call("get_Transform"):call("get_Position")
            local s = coop8_friend_pos(now, 1)
            return finish(false, "override gone for 1 s: still hidden" .. (s and string.format(" (the friend %.2f m from us, %.2f m from the camera; at the start %.2f)",
                math.sqrt((s.px - p.x) ^ 2 + (s.pz - p.z) ^ 2), math.sqrt((s.px - c.x) ^ 2 + (s.pz - c.z) ^ 2), ME.d0 or -1) or " (no friend)"))
        end
        return finish(true, "away: drawn again")
    end
end)
return "started"
