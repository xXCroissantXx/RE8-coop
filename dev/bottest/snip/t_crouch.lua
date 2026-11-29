-- t_crouch.lua (dev test, pure): the crouch flag in the body samples also covers crouching with a weapon out
-- (third-person weapon lists: clips 4000-4999 are crouch clips; playtest 2026-11-29, cellar with handguns out).
if not coop8_ghost_is_crouch then return "FAIL coop8_ghost_is_crouch missing" end
local out, bad = {}, 0
local function check(mid, bt, want)
    local got = coop8_ghost_is_crouch(mid, bt)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = string.format("%s is_crouch(%d,%d) = %s (want %s)", got == want and "PASS" or "FAIL", mid, bt, tostring(got), tostring(want))
end
check(12, 0, true)        -- Hands_Crouch_Loop
check(42, 0, true)        -- crouch walk
check(10, 0, false)       -- stand
check(4001, 100, true)    -- handgun crouch idle (4000s)
check(4030, 30, true)     -- knife crouch walk
check(2001, 100, false)   -- handgun ready idle
check(4001, 0, false)     -- 4000s without a weapon are other clips
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
