"""t_mannequin.py (dev only; both games at ch10_pair.py Chapter10_2_3): Rose's mannequins (em1400) stand still while ANY player looks at them.
  nobody looks: it comes; only the one whose game doesn't run it looks: it stands (with the fix off, as in v0.8.4: it comes on under their eyes); both look away: it comes again"""
import os, sys, time, subprocess, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from story_run import src, lua
import pb
HERE = os.path.dirname(os.path.abspath(__file__)); bad = []
def ok(w, v, more=""): print("PASS" if v else "FAIL", w, more, flush=True); v or bad.append(w)
def do(c, t): o, r = lua(c, t); return r.strip().split("\n")[-1] if r.strip() else ""
FIND = "local b,bi for id,e in pairs(coop8_enemies.tracked) do if id:find('/em140%d') and not e.dead and coop8_alive(e.go) then b,bi=e,id break end end "
def man(c):
    r = do(c, FIND + """if not b then return '' end local q=b.go:call('get_Transform'):call('get_Position') local p=B.player():call('get_Transform'):call('get_Position')
      local th=b.up:call('get_think') coop8_hide.asking=true local ok,s=pcall(th.call,th,'isCameraInSight') coop8_hide.asking=false local au=b.up:call('get_actionUpdater') local ca=au and au:get_field('CurrentAction')
      return string.format('%s|%.2f|%.2f|%.2f|%s|%s|%.1f|%s', bi, q.x,q.y,q.z, coop8_enemies.puppets[bi] and 'copy' or 'runs', tostring(s), math.sqrt((p.x-q.x)^2+(p.z-q.z)^2), ca and ca:get_type_definition():get_name() or '-')""").split("|")
    return dict(id=r[0], p=tuple(map(float, r[1:4])), runs=r[4] == "runs", sees=r[5] == "true", d=float(r[6]), act=r[7]) if len(r) == 8 else None
def gaze(c, how):          # "at" it, "away" from it, None
    if how is None: return do(c, "PB.gaze=nil return 1")
    do(c, "PB.on=true PB.mode=nil PB.fight=false PB.gaze=function() " + FIND + f"if b then return b.go:call('get_Transform'):call('get_Position'), {'true' if how == 'away' else 'false'} end end return 1")
def moved(c, sec):
    a = man(c); time.sleep(sec); b = man(c); return (math.dist(a["p"], b["p"]), a, b) if a and b else (None, a, b)
if "stay" not in sys.argv:
    print(subprocess.run([sys.executable, "-I", "-X", "utf8", os.path.join(HERE, "ff.py"), os.environ.get("FLOW", "c10_2_3_Main"), os.environ.get("STEP", "170")], capture_output=True, text=True, timeout=200).stdout[-120:])
for c in "AB": print(c, pb.load(c)[:80]); do(c, "B.god_on() PB.pause=false return 1")
SPOT = tuple(map(float, os.environ.get("SPOT", "-752.0,-57.4,29.2" if "old" in sys.argv else "-772.3,-57.5,33.2").split(",")))
if "FLOW" not in os.environ:
  for i, c in enumerate("AB"): do(c, f"return B.warp({-775.3+i*0.9},-57.5,12.0)")          # (the story's own way: past the zone at -772,33, which brings the first one out)
time.sleep(6)
for i, c in enumerate("AB"): do(c, f"return B.warp({SPOT[0]+i*0.9},{SPOT[1]},{SPOT[2]})")
time.sleep(5); t0 = time.time()
ALL = "local o={} for id,e in pairs(coop8_enemies.tracked) do pcall(function() local q=e.go:call('get_Transform'):call('get_Position') o[#o+1]=string.format('%s%s %.0f,%.0f,%.0f',id:match('[^/]+$'),e.dead and ' dead' or '',q.x,q.y,q.z) end) end return #o..': '..table.concat(o,'; ')"
while time.time() - t0 < 60 and not (man("A") and man("B")):          # (they come out a while after the jump)
    time.sleep(5); print(f"  waited {time.time()-t0:.0f} s | A {do('A', ALL)[:200]} | B {do('B', ALL)[:200]}", flush=True)
    for i, c in enumerate("AB"): do(c, f"return B.warp({SPOT[0]+i*0.9},{SPOT[1]},{SPOT[2]})")
for c in "AB": print(c, man(c))
if not man("A") or not man("B"): print("T-MANNEQUIN FAIL no mannequin in one of the games"); sys.exit(1)
if "look" in sys.argv: sys.exit(0)
if "go" in sys.argv:          # (the story's own words for it: off with it, and the kind that stands still under your eyes)
    for c in "AB": print(c, do(c, "DG_SEND=true DG_STATE='DarumaSanGaKoronda' " + src("snip/_doll_go.lua"))[-90:])
    time.sleep(3)
    for c in "AB": print(c, man(c))
if "house" in sys.argv:          # (the dolls' house, c10_2_2_Main 440: a long way for it to come, and short looks, as it's quick: ground known from route_walk)
    SP = [(-286.5, -24.2, 9.0), (-291.0, -24.2, 10.3)]          # (the stairs side: the other way a shut door keeps it in)
    for i, c in enumerate("AB"): do(c, f"return B.warp({-291.5 + i * .5},-22.9,12.0)"); gaze(c, "at")          # (it only sets off once it has been looked at)
    t = time.time()
    while time.time() - t < 8 and not (man("A")["sees"] or man("B")["sees"]): time.sleep(.2)
    time.sleep(1); print("   seen first:", man("A")["sees"], man("B")["sees"], flush=True)
    seen = 0; T0 = time.time()
    for rnd in range(12):
        if seen == 3 or time.time() - T0 > 95: break
        x, y, z = SP[rnd % 2]; [gaze(c, "away") for c in "AB"]; [do(c, f"return B.warp({x + i * .8},{y},{z})") for i, c in enumerate("AB")]; time.sleep(1.0)
        R = "A" if man("A")["runs"] else "B"; O = "AB"[R == "A"]; t = time.time(); way = 0; last = man(R)["p"]
        while time.time() - t < 6 and way < .8: m = man(R); way += math.dist(m["p"], last); last = m["p"]; time.sleep(.1)
        gaze(O, "at"); t = time.time()
        while time.time() - t < 2 and not man(O)["sees"]: time.sleep(.1)
        if way < .8 or not man(O)["sees"]: print(f"   (round {rnd + 1}: came {way:.1f} m, {O} sees it {man(O)['sees']}: a wall between, or it is upon them; not counted)", flush=True); continue
        seen += 1; time.sleep(.6); own = lambda: do(R, FIND + "coop8_hide.asking=true local v=b.up:call('get_think'):call('isCameraInSight') coop8_hide.asking=false return tostring(v)")
        d, a, b = moved(R, 1.5); s, e = man(O)["sees"], own()
        ok(f"round {rnd + 1}: it came {way:.1f} m unseen, and stands while only {O} looks", s and e == "false" and d < .1, f"moved {d:.2f} m, {b['act']}, {b['d']} m off; {O} sees {s}, {R}'s own eyes {e}")
        do(R, "MQ_w = MQ_w or coop8_hide_see_fresh coop8_hide_see_fresh=function() return false end return 1"); time.sleep(.9); d, a, b = moved(R, .8); print(f"   (control, the sharing off: {d:.2f} m, {b['act']})", flush=True); do(R, "coop8_hide_see_fresh=MQ_w return 1")
    ok("three rounds with a clear view", seen == 3, seen)
    for c in "AB": gaze(c, None)
    print("T-MANNEQUIN", "PASS" if not bad else "FAIL " + "; ".join(bad)); sys.exit(bool(bad))
for rnd in range(3):
    for c in "AB": gaze(c, "away")
    time.sleep(3); a, b = man("A"), man("B"); R = "A" if a["runs"] else "B"; O = "AB"[R == "A"]
    ok(f"round {rnd+1}: one game runs it", a["runs"] != b["runs"], f"{R} runs it, {man(R)['d']} m off")
    d0, x, y = moved(R, 4); ok("nobody looks: it comes", d0 is not None and d0 > 0.5, f"{d0} {y and y['act']}")
    gaze(O, "at"); time.sleep(2.0); s = man(O); ok(f"{O} looks at it (its game's own word)", s["sees"], s)
    d1, x, y = moved(R, 4); ok(f"only {O} looks: it stands", d1 is not None and d1 < 0.15, f"{d1} {y and y['act']} {R} sees={y and y['sees']}")
    do(R, "coop8_hide.asking_was=true MQ_w=coop8_hide_see_fresh coop8_hide_see_fresh=function() return false end return 1"); time.sleep(1.5)
    d2, x, y = moved(R, 3); print("   (control, the fix off:", d2, y and y["act"], ")"); do(R, "coop8_hide_see_fresh=MQ_w return 1")
    gaze(O, "away"); time.sleep(3); d3, x, y = moved(R, 4); print("   looks away again:", d3, y and y["act"], y and y["d"])
    for i, c in enumerate("AB"): gaze(c, None); do(c, f"return B.warp({SPOT[0]+i*0.9},{SPOT[1]},{SPOT[2]})")
    time.sleep(4)
print("T-MANNEQUIN", "PASS" if not bad else "FAIL " + "; ".join(bad))
