-- t_enemy_lines.lua (dev test, pure): a copy of an enemy the friend's game runs is played back from its lines at the
-- moment the friend's body is drawn, blended between the lines around it, instead of chasing the newest line (owner
-- 2026-12-01: "the lycans seem to have a little bit of rubberbanding"; bot B: a copy's speed went from 0.2 to 2.5
-- times the real one's as each line came in, 15 a second).
--   coop8_enemies_line_push(buf, t, v, f, xl)  keeps { t, v, f, xl } newest last (20 at most: the copies are drawn up to 0.8 s + DELAY back, 15 lines a second); an older time is
--                                               dropped (false), a time more than 1 s back starts the list over
--   coop8_enemies_line_at(buf, rt)             v at rt (x y z blended, the turn blended the short way round), and the
--                                               newest line at or before rt (its clip and layers: f, xl); past the
--                                               newest line, carried on at its last speed for 0.1 s at most, then held,
--                                               unless that speed is over 12 m/s (a warp in the friend's game): held
local push, at = coop8_enemies_line_push, coop8_enemies_line_at
if not (push and at) then return "FAIL coop8_enemies_line_push / coop8_enemies_line_at missing" end
local out, bad = {}, 0
local function check(what, ok, detail)
    if not ok then bad = bad + 1 end
    out[#out + 1] = (ok and "ok   " or "BAD  ") .. what .. (detail and (": " .. detail) or "")
end
local function near(a, b) return a and b and math.abs(a - b) < 1e-4 end
local s45, c45 = math.sin(math.rad(45)), math.cos(math.rad(45))       -- 90 degrees about Y: (0, sin 45, 0, cos 45)
local buf = {}
push(buf, 10.0, { 0, 0, 0,  0, 0, 0, 1 }, { 1 }, { [3] = { 1500 } })
push(buf, 10.1, { 0.5, 0, 0,  0, 0, 0, 1 }, { 2 }, nil)
push(buf, 10.2, { 1.0, 0, 0,  0, s45, 0, c45 }, { 3 }, nil)
local v, cur = at(buf, 10.15)
check("between two lines: the place blended", v and near(v[1], 0.75), v and string.format("x %.3f", v[1]))
check("between two lines: the turn blended (45 degrees about Y)", v and near(math.abs(v[5]), math.sin(math.rad(22.5))) and near(math.abs(v[7]), math.cos(math.rad(22.5))),
    v and string.format("%.4f %.4f %.4f %.4f", v[4], v[5], v[6], v[7]))
check("between two lines: the clip of the line before", cur and cur.f[1] == 2, cur and tostring(cur.f[1]))
v, cur = at(buf, 10.0)
check("on a line: that line, its layers", v and near(v[1], 0) and cur and cur.f[1] == 1 and cur.xl and cur.xl[3] and cur.xl[3][1] == 1500)
v, cur = at(buf, 9.0)
check("before the first: the first", v and near(v[1], 0) and cur and cur.f[1] == 1)
v, cur = at(buf, 10.25)
check("past the newest: carried on at its last speed (5 m/s)", v and near(v[1], 1.25), v and string.format("x %.3f", v[1]))
check("past the newest: its turn, its clip", v and near(v[5], s45) and cur and cur.f[1] == 3)
v = at(buf, 10.9)
check("long past the newest: carried on 0.1 s at most", v and near(v[1], 1.5), v and string.format("x %.3f", v[1]))
local b2 = {}
push(b2, 1.0, { 0, 0, 0,  0, 0, 0, 1 }, { 1 }, nil)
push(b2, 1.1, { 5, 0, 0,  0, 0, 0, 1 }, { 2 }, nil)
v = at(b2, 1.15)
check("past a jump (50 m/s, a warp there): held", v and near(v[1], 5), v and string.format("x %.3f", v[1]))
local b3 = {}
push(b3, 1.0, { 2, 0, 0,  0, 0, 0, 1 }, { 1 }, nil)
v, cur = at(b3, 1.5)
check("one line only: that line", v and near(v[1], 2) and cur and cur.f[1] == 1)
local b4 = {}
for i = 1, 25 do push(b4, i * 0.1, { i, 0, 0,  0, 0, 0, 1 }, { i }, nil) end
check("at most 20 lines, the newest kept", #b4 == 20 and b4[1].f[1] == 6 and b4[20].f[1] == 25, #b4 .. " lines")
check("an older time is dropped", push(b4, 2.45, { 99, 0, 0,  0, 0, 0, 1 }, { 99 }, nil) == false and #b4 == 20 and b4[20].f[1] == 25)
push(b4, -5.0, { 7, 0, 0,  0, 0, 0, 1 }, { 7 }, nil)
check("a time far back starts over (the friend's game restarted)", #b4 == 1 and b4[1].f[1] == 7, #b4 .. " lines")
v, cur = at({}, 1.0)
check("no lines: nil", v == nil and cur == nil)
-- the jaw goes with the lines (owner 2026-12-01: "sometimes their jaw gets stretched back"; bot B: a copy's jaw 17
-- degrees off the real one's for 15 s, the same clip on both - the real one's jaw isn't its clip's alone)
--   coop8_enemies_jaw_token(q) / coop8_enemies_jaw_parse(word)   " J:x:y:z:w" in an "e" line, and back
local tok, parse = coop8_enemies_jaw_token, coop8_enemies_jaw_parse
check("jaw token functions", tok ~= nil and parse ~= nil)
if tok and parse then
    local w = tok({ x = -0.374, y = -0.374, z = -0.6, w = 0.6 })
    local q = parse((w:gsub("^ ", "")))
    check("jaw token round trip", q and near(q[1], -0.374) and near(q[4], 0.6), w)
    check("not a jaw token: nil", parse("L3:1500:50:0.0:0.60:7:1") == nil and parse("1.5") == nil)
end
local b5 = {}
push(b5, 2.0, { 0, 0, 0,  0, 0, 0, 1,  0, 0, 0, 1 }, { 1 }, nil)
push(b5, 2.1, { 0.5, 0, 0,  0, 0, 0, 1,  s45, 0, 0, c45 }, { 2 }, nil)
v = at(b5, 2.05)
check("the jaw blended between two lines (45 degrees about X)", v and near(math.abs(v[8]), math.sin(math.rad(22.5))) and near(math.abs(v[11]), math.cos(math.rad(22.5))),
    v and string.format("%s %s %s %s", tostring(v[8]), tostring(v[9]), tostring(v[10]), tostring(v[11])))
v = at(b5, 2.15)
check("past the newest: its jaw kept", v and near(v[8], s45) and near(v[11], c45), v and string.format("%s %s", tostring(v[8]), tostring(v[11])))
-- a snapshot over CoopNet's 6000 bytes is dropped whole (review 2026-12-01: the jaw, longer layers and dead enemies'
-- lines made the enemies' lines longer): the nearest enemies' lines first, as many as fit
--   coop8_enemies_fit_lines(items, budget) -> lines   items = { { d = distance, line = "e ..." } }
local fit = coop8_enemies_fit_lines
check("fit_lines function", fit ~= nil)
if fit then
    local items = { { d = 30, line = string.rep("c", 99) }, { d = 5, line = string.rep("a", 99) }, { d = 12, line = string.rep("b", 99) } }
    local got = fit(items, 250)
    check("the nearest first, as many as fit (2 of 3 in 250 bytes)", #got == 2 and got[1]:sub(1, 1) == "a" and got[2]:sub(1, 1) == "b", #got .. " lines")
    got = fit({ { d = 1, line = "x" } }, 0)
    check("none fit: none", #got == 0)
    got = fit({}, 1000)
    check("no lines: none", #got == 0)
end
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
