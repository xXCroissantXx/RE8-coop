-- t_rocket_rules.lua (dev test, pure): the Gyrojet's rocket in the friend's game (coop8_rocket.lua). The shooter's game says where it
-- started, which way and how fast it flies ("wrkt"), then where it ended ("wrke"); the friend's game flies one there.
local out, bad = {}, 0
local function check(what, got, want)
    local ok = got == want
    if not ok then bad = bad + 1 end
    out[#out + 1] = (ok and "PASS " or "FAIL ") .. what .. ": " .. tostring(got) .. (ok and "" or " (want " .. tostring(want) .. ")")
end
local line, parse, at, turn = coop8_rocket_line, coop8_rocket_parse, coop8_rocket_at, coop8_rocket_turn
if not (line and parse and at and turn) then return "FAIL coop8_rocket_* missing" end
local from, way = { x = 1, y = 2, z = 3 }, { x = 0, y = 0, z = 1 }
local l = line(7, from, way, 0.7, 0.014)
check("its line", l, "wrkt 7 1.00 2.00 3.00 0.0000 0.0000 1.0000 50.0")
check("no line without a frame time", line(7, from, way, 0.7, 0), nil)
check("no line without a move", line(7, from, way, 0, 0.014), nil)
check("no line without a way", line(7, from, { x = 0, y = 0, z = 0 }, 0.7, 0.014), nil)
local r = parse(l)
check("read back: id", r and r.id, 7) check("read back: speed", r and r.v, 50)
check("a broken line", parse("wrkt 7 1 2 3"), nil)
check("not a number", parse("wrkt 7 1 2 x 0 0 1 50"), nil)
check("nan", parse("wrkt 7 1 2 nan 0 0 1 50"), nil)
check("a mad speed", parse("wrkt 7 1 2 3 0 0 1 99999"), nil)
check("a way that isn't one long", parse("wrkt 7 1 2 3 0 0 9 50"), nil)
local p, over = at(r, 0.1)
check("0.1 s on: where", string.format("%.1f %.1f %.1f", p.x, p.y, p.z), "1.0 2.0 8.0") check("0.1 s on: flying", over, false)
p, over = at(r, 9) check("9 s on, no end heard: gone", over, true)
r.stop = { x = 1, y = 2, z = 13 }
p, over = at(r, 0.1) check("its end known, not there yet", over, false)
p, over = at(r, 0.25) check("its end reached: there", string.format("%.1f", p.z), "13.0") check("its end reached: over", over, true)
r.v, r.stop = 1, { x = 1, y = 2, z = 13, t = 0.1 }          -- (a slow frame at the shot: told ten times too slow)
p, over = at(r, 0.2) check("its end heard, far too slow: flying on a moment", over, false)
p, over = at(r, 0.4) check("... then over, not crawling on", over, true)
r.v = 50
local function q(x, y, z) local w, a, b, c = turn({ dx = x, dy = y, dz = z }) return string.format("%.2f %.2f %.2f %.2f", w, a, b, c):gsub("%-0%.00", "0.00") end
check("turned: ahead", (q(0, 0, 1)), "1.00 0.00 0.00 0.00")
check("turned: as the game's own (bot B)", (q(0.915, 0.001, -0.403)), "0.55 0.00 0.84 0.00")
check("turned: straight up", (q(0, 1, 0)), "0.71 -0.71 0.00 0.00")
return (bad == 0 and "PASS all" or "FAIL " .. bad) .. string.char(10) .. table.concat(out, string.char(10))
