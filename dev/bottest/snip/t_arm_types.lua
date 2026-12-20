-- t_arm_types.lua (dev test, playtest 2026-12-19: "I see the karambit but the idle and swinging animations aren't
-- present"; "I can see the rocket pistol but I don't see the animations"). The friend's arm poses come with their
-- weapon type (Motion.TargetBankType); a game that doesn't own Chris's bonus weapons has no clips for the Gyrojet's
-- type 300 (aim 2101, fire 2150/2153) or the karambit's 310 (swing 2150) (bot B, every character): the arms played
-- nothing. Each pose below must really play (its id on layer 1, EndFrame > 0 and not the 30 frames of the 2000 asked
-- for just before it, which a refused clip leaves behind).
--   running ...  ->  TAT.result
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local CASES = { { 2101, 300 }, { 2150, 300 }, { 2150, 310 }, { 2001, 310 }, { 2150, 30 }, { 2101, 100 } }
TAT = { result = nil, i = 0, f = 0, got = {} }
local g = {} TAT.g = g
re.on_frame(function()
    if TAT.g ~= g or TAT.result then return end
    TAT.f = TAT.f + 1
    local step = TAT.f % 6
    local c = CASES[TAT.i]
    if step == 1 then
        TAT.i = TAT.i + 1
        if TAT.i > #CASES then
            TAT.result = (TAT.bad and "FAIL " or "PASS ") .. table.concat(TAT.got, ", ")
            return
        end
        coop8_ghost_upper(2000, 100)
    elseif step == 3 then
        coop8_ghost_upper(c[1], c[2])
    elseif step == 5 then
        local r = coop8_ghost_body()
        local mo = r and safe(r.call, r, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
        local layer = mo and safe(mo.call, mo, "getLayer", 1)
        local id = layer and safe(layer.call, layer, "get_MotionID")
        local e = layer and tonumber(safe(layer.call, layer, "get_EndFrame") or 0) or 0
        local ok = id == c[1] and e > 0 and math.floor(e) ~= 30
        if not ok then TAT.bad = true end
        TAT.got[#TAT.got + 1] = c[1] .. "@" .. c[2] .. (ok and " plays" or " NOT (" .. tostring(id) .. ", " .. math.floor(e) .. ")")
    end
end)
return "running ..."
