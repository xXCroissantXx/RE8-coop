"""t_ladder_down.py (dev; both games in play, linked, near a ladder): A climbs down a ladder and B sees the body do it.
    python -I -X utf8 t_ladder_down.py [A|B]   (who climbs)"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip, check, done
c = "B" if "B" in sys.argv[1:] else "A"; o = "A" if c == "B" else "B"
LIST = """local o = {} for _, l in ipairs(B.find_all('app.Ladder')) do pcall(function()
 local u, d = l:get_field('UpStartColliderGameObject'), l:get_field('DownStartColliderGameObject')
 u, d = u:call('get_Transform'):call('get_Position'), d:call('get_Transform'):call('get_Position')
 o[#o+1] = string.format('%s %.2f %.2f %.2f %.2f %.2f %.2f', l:call('get_GameObject'):call('get_Name'), u.x, u.y, u.z, d.x, d.y, d.z) end) end return table.concat(o, '|')"""
ME = "local p = B.player():call('get_Transform'):call('get_Position') local l = B.player():call('getComponent(System.Type)', sdk.typeof('via.motion.Motion')):call('getLayer', 0) return string.format('%.2f %.2f %.2f %s', p.x, p.y, p.z, tostring(l:call('get_Jacked')))"
SEEN = "local f = coop8_ghost_where and coop8_ghost_where() return f and string.format('%.2f %.2f %.2f', f.x, f.y, f.z) or 'nil'"
for k in "AB": lua(k, "return tostring(B.god_on())")
print(lua(c, snip("_ladder_keys.lua")))
ls = [x.split() for x in lua(c, LIST).split("|") if len(x.split()) == 7]; me = [float(v) for v in lua(c, ME).split()[:3]]
print(len(ls), "ladders;", me)
ls.sort(key=lambda x: sum((float(x[4 + i]) - me[i]) ** 2 for i in range(3)))
if not ls: print("SKIP no ladder loaded here"); sys.exit(3)
n, bx, by, bz, tx, ty, tz = ls[0][0], *map(float, ls[0][1:]); print("ladder", ls[0])
lua(c, f"return tostring(B.warp({tx}, {ty - .6}, {tz}))"); lua(o, f"return tostring(B.warp({bx + 2.5}, {by - .6}, {bz + 1.5}))"); time.sleep(3)
print("on:", lua(c, "for _, l in ipairs(B.find_all('app.Ladder')) do if l:call('get_GameObject'):call('get_Name') == '%s' then return tostring(pcall(l.call, l, 'DownStartEvent', B.player())) end end" % n))
time.sleep(3.5); top = lua(c, ME).split(); print("hanging", top, "| seen", lua(o, SEEN))
lua(c, "LK.dir = 180.0 LK.on = true return 1"); rows = []; t0 = time.time()
while time.time() - t0 < 14:
    a, s = lua(c, ME).split(), lua(o, SEEN).split(); rows.append((float(a[1]), float(s[1]) if len(s) == 3 else None, a[3])); time.sleep(.35)
    if a[3] == "false" and len(rows) > 6: break
lua(c, "LK.on = false return 1"); time.sleep(1.5); end, s = lua(c, ME).split(), lua(o, SEEN).split()
print(rows, "\nend", end, "seen", s)
check("it climbs down", ty - float(end[1]) > .7 * (ty - by), (top, end)); check("and is off it at the bottom", end[3] == "false")
gap = [abs(a - b) for a, b, _ in rows if b is not None]
check("the friend sees the body come down with it", gap and max(gap) < .8 and sum(gap) / len(gap) < .35, gap and (round(max(gap), 2), round(sum(gap) / len(gap), 2)))
check("both stand at one place after it", len(s) == 3 and sum((float(end[i]) - float(s[i])) ** 2 for i in range(3)) < .1, (end, s))
sys.exit(done("LADDER_DOWN"))
