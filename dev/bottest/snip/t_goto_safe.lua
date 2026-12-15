-- t_goto_safe.lua (dev test, pure): "Go to my friend" (and the join's and the story's own moves) never puts our player
-- at a friend who is falling or has died for real. A friend who is only down is gone to: that is how they get up.
--   coop8_ghost_fall_speed(buf)            m/s downwards over the last FALL_SPAN s of the friend's samples (0: not enough)
--   coop8_menu_goto_block(fall, dead_ago, alive_since)   why not now (text), or nil
local speed, block = coop8_ghost_fall_speed, coop8_menu_goto_block
if not (speed and block) then return "FAIL coop8_ghost_fall_speed / coop8_menu_goto_block missing" end
local out, bad = {}, 0
local function check(what, got, want)
    local ok = got == want
    if not ok then bad = bad + 1 end
    out[#out + 1] = (ok and "ok   " or "BAD  ") .. what .. ": " .. tostring(got)
end
local function run(vy, n, dt)              -- n samples, dt s apart, moving vy m/s up
    local b = {}
    for i = 0, n - 1 do b[#b + 1] = { t = 100 + i * dt, py = 5 + vy * i * dt } end
    return b
end
local function near(a, b) return math.abs(a - b) < 0.05 end
check("no samples: 0", speed({}), 0)
check("one sample: 0", speed(run(-9, 1, 0.033)), 0)
check("too short a time: 0", speed(run(-9, 3, 0.033)), 0)
check("standing: 0", speed(run(0, 20, 0.033)), 0)
check("down stairs at 2.5", near(speed(run(-2.5, 20, 0.033)), 2.5), true)
check("falling at 9", near(speed(run(-9, 20, 0.033)), 9), true)
check("going up: not positive", speed(run(3, 20, 0.033)) <= 0, true)
local b = run(-9, 20, 0.033)
for i = 1, 12 do b[#b + 1] = { t = b[#b].t + 0.033, py = b[#b].py } end
check("fell and landed 0.4 s ago: 0", speed(b), 0)
check("standing friend: go", block(0, nil, nil), nil)
check("down stairs: go", block(2.5, nil, nil), nil)
check("falling: no", type(block(9, nil, nil)), "string")
check("died 5 s ago: no", type(block(0, 5, nil)), "string")
check("died 5 s ago, alive again since: go", block(0, 5, 1), nil)
check("died 40 s ago: go", block(0, 40, nil), nil)
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
