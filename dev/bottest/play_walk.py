"""play_walk.py (dev only): a chapter PLAYED by two test games, not pushed: route_walk.py's story, but A walks to every place with the controller, looks around and uses what's there on the way,
both fight what attacks them with their guns, can go down and get each other up; B is a companion of its own. Only what they can't do is done the old way (a warp, a push), and written down:
    MISS warp / push / kill ...    = the bots couldn't (a bot's limit, or a real blockade: look)
    ODD ...                        = something a player would report: stuck, apart, the friend's body elsewhere, a scene that won't end, an error in the log
usage, both games linked and at the chapter's start:   python -I play_walk.py [max_steps] [route_walk's switches]      env MORTAL=0: the bots can't be hurt      LOOK=<s>: how long they look around at each stop (20)"""
import math, os, re, sys, threading, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import route_walk as rw
import pb
from v8bots import COPIES
import sweep_use
SWEEP = int(os.environ.get("SWEEP", 0))
raw = rw.lua
LOOK = float(os.environ.get("LOOK", 20)); MORTAL = os.environ.get("MORTAL", "1") == "1"
T0 = time.time(); seen_err = {c: 0 for c in "AB"}; tally = {"walked": 0, "warp": 0, "push": 0, "kill": 0, "played": 0, "fought": 0}; odd = []
def out(s): print(f"   [{time.time()-T0:5.0f}] {s}", flush=True)
def one(c, code, t=10):
    ok, s = raw(c, code, t); return s.strip().splitlines()[-1] if ok and s.strip() else ""
def pos(c):
    s = one(c, "local p=B.player():call('get_Transform'):call('get_Position') return p.x..' '..p.y..' '..p.z")
    try: return tuple(float(v) for v in s.split())
    except ValueError: return None
def mode(c, m, explore=None, reach=None):
    explore = not SWEEP if explore is None else explore          # (the sweep uses everything itself: no side steps on the way)
    one(c, f"PB.mode={'nil' if m is None else repr(m)} PB.explore={str(explore).lower()} PB.reach={reach or 'nil'} PB.on=true return 1")
def note_odd(s): odd.append(s); out("ODD " + s)
ghost_t, last_odd = {}, {}
def health_check(where):
    """once a stop: errors in the logs, the friend's body where the friend is, both able to move"""
    for c in "AB":
        try: t = open(os.path.join(COPIES[c], "re2_framework_log.txt"), encoding="utf-8", errors="replace").read()
        except OSError: continue
        for l in t[seen_err[c]:].splitlines():
            if re.search(r"\[coop8_\w+\].*(rror|attempt to)", l) and "error=-" not in l and "error=" not in l: note_odd(f"{where}: {c}'s log: {l[27:230]}")
        seen_err[c] = len(t)
    a, b = pos("A"), pos("B")
    if a and b:
        for c, real in (("A", b), ("B", a)):        # what c sees of the other
            s = one(c, "local s=coop8_friend_pos(os.clock()) return s and (s.px..' '..s.py..' '..s.pz) or 'none'")
            try: g = tuple(float(v) for v in s.split())
            except ValueError: g = None
            if g is None: last_odd[c] = last_odd.get(c, 0) + 1
            elif math.dist(g, real) > 6: last_odd[c] = last_odd.get(c, 0) + 1
            else: last_odd[c] = 0
            if last_odd[c] == 3: note_odd(f"{where}: {c} sees the friend {'nowhere' if g is None else 'off by %.0f m' % math.dist(g, real)}")
def walk_to(c, x, y, z, sec=45, r=0.6):
    """there by foot, looking at things on the way: True, or what stopped it"""
    one(c, f"PB.res=nil PB.stop() PB.using=nil PB.explore={'false' if SWEEP else 'true'} PB.mode='lead' PB.aim={{x={x},y={y},z={z},r={r}}} return 1")
    t1 = time.time(); last = ""; at = None; at_t = t1; far = None; n_stuck = 0
    while time.time() - t1 < max(sec, 60) + (far or 0) * 1.5:
        time.sleep(1); s = one(c, "return PB.say()"); last = s
        p = pos(c)
        if not p: continue
        d = math.dist((p[0], p[2]), (x, z))
        if far is None: far = d
        if d < r + 1.0 and abs(p[1] - y) < 2.5: one(c, "PB.aim=nil PB.mode=nil return 1"); return True
        if re.match(r"(scene|fight|down|use|read)", s): at_t = time.time(); continue
        if at is None or math.dist(at, p) > 1.5: at, at_t = p, time.time()
        if "res=stuck" in s or "res=no way" in s: one(c, "PB.res=nil return 1"); n_stuck += 1
        if n_stuck >= 3 or time.time() - at_t > 25: break
    one(c, "PB.aim=nil PB.mode=nil PB.stop() return 1")
    return last[:150]
WARP = re.compile(r"return B\.warp\(\s*(-?[\d.]+),\s*(-?[\d.]+),\s*(-?[\d.]+)\s*\)\s*$")
state = {"flow": None}
def lua(c, code, timeout=30):
    m = WARP.match(code.strip())
    if m:
        x, y, z = map(float, m.groups()); p = pos(c)
        if p and math.dist(p, (x, y, z)) < 250:
            r = walk_to(c, x, y, z)
            if r is True: tally["walked"] += 1; mode(c, "with" if c == "B" else None); return True, "walked"
            tally["warp"] += 1; out(f"MISS warp {c} {tuple(round(v,1) for v in p)} -> {x:.1f},{y:.1f},{z:.1f}: {r}")
        r = raw(c, code, timeout); time.sleep(3); mode(c, "with" if c == "B" else None); return r
    if code is rw.KILL_ALL:
        t1 = time.time()
        for b in "AB": one(b, "PB.fight=true return 1")
        while time.time() - t1 < 90:
            left = one(c, "local n=0 for id,e in pairs(coop8_enemies.tracked) do if not e.dead and coop8_alive(e.go) and e.go:call('get_DrawSelf')==true then local p,q=B.player():call('get_Transform'):call('get_Position'),e.go:call('get_Transform'):call('get_Position') if (p-q):length()<40 then n=n+1 end end end return n")
            if left == "0": tally["fought"] += 1; out(f"fought it out in {time.time()-t1:.0f} s"); return True, "fought"
            near = one(c, "local b,bd for id,e in pairs(coop8_enemies.tracked) do if not e.dead and coop8_alive(e.go) and e.go:call('get_DrawSelf')==true then local p,q=B.player():call('get_Transform'):call('get_Position'),e.go:call('get_Transform'):call('get_Position') local d=(p-q):length() if d<40 and (not bd or d<bd) then b,bd=q,d end end end if b and not PB.foe and not PB.to then PB.go(b.x,b.y,b.z,5) end return tostring(bd)")
            time.sleep(1.5)
        tally["kill"] += 1; out(f"MISS kill: {left} still up after 90 s")
        return raw(c, code, timeout)
    m = re.search(r'SR\.send_next\("([^"]+)"\)', code)
    if m and c == "A":
        flow = m.group(1); cur, _ = rw.next_node(flow)
        # what the step waits for, done by hand: the things its trees name, then whatever is around
        for t in rw._route.get((flow, cur), []):
            q = t["zone"].split()[:3]
            if t["zone"] == "-" or len(q) < 3 or not any(abs(float(v)) > .01 for v in q): continue
            r = walk_to("A", *map(float, q), sec=40, r=1.0)
            one("A", "PB.used={} PB.mode='with' PB.explore=true PB.reach=4 return 1")
            if rw.wait_node(flow, cur, 12) != cur: tally["played"] += 1; mode("A", None); return True, "played"
        one("A", "PB.used={} PB.mode='lead' PB.aim=nil PB.explore=true PB.reach=25 return 1")
        if rw.wait_node(flow, cur, LOOK) != cur: tally["played"] += 1; mode("A", None); return True, "played"
        mode("A", None); tally["push"] += 1; w = "; ".join(sorted({(t["waits"] or t["tree"]) for t in rw._route.get((flow, cur), [])}))
        out(f"MISS push {flow} {cur}: {w[:140]} | A {one('A','return PB.say()')[:120]}")
        return raw(c, code, timeout)
    if "B.god_on()" in code and MORTAL: code = code.replace("B.god_on()", "B.god_off()")
    return raw(c, code, timeout)
rw.lua = lua
_read = rw.read_route
def read_route(): rw._route = _read(); return rw._route
rw._route = {}; rw.read_route = read_route
_snap = rw.snap
FADE = """local f=sdk.get_managed_singleton('app.FadeManager') local l=tostring(f:call('getLastRequestedFadeOutLabel')) if l~='SceneTransition' or f:call('get_step')~=3 then return 'no' end
if FADE_AT and os.clock()-FADE_AT>25 then f:call('requestFadeIn',l) FADE_AT=nil return 'cleared' end FADE_AT=FADE_AT or os.clock() return 'dark'"""
def fade_check(c):
    """a chapter started straight away keeps the start's black fade, and no prompt shows under it (Rose's 10_2_2, 2026-12-30)"""
    r = raw(c, FADE)[1] if isinstance(raw(c, "return 1"), tuple) else raw(c, FADE)
    if "dark" in str(r): time.sleep(26); r = raw(c, FADE); r = r[1] if isinstance(r, tuple) else r
    if "cleared" in str(r): out(f"{c}: the start's black fade was still on, cleared")
def snap(c):
    fade_check(c)
    if c == "A": health_check(state.get("at") or "start")
    if c == "A" and SWEEP:
        sweep_use.sweep(state.get("at") or "", 28, SWEEP, out); mode("A", None); mode("B", "with")
    return _snap(c)
rw.snap = snap
_next = rw.next_node
def together():
    """B left far behind (a lift between two areas, a scene that took A along): put next to A, as the bots don't find the way through a load (2026-12-30)"""
    a, b = pos("A"), pos("B")
    if a and b and math.dist(a, b) > 60:
        out(f"B is {math.dist(a, b):.0f} m behind: put next to A"); raw("B", f"return B.warp({a[0]+.8:.2f}, {a[1]+.1:.2f}, {a[2]:.2f})"); time.sleep(4); mode("B", "with")
start_ch = [None]
def lost():
    """a restart loads the newest save on disk, which isn't this chapter's (2026-12-30: 2_4 went on in the castle): stop, the rest would be about nothing"""
    ch = rw.chapter("A")
    if ch and start_ch[0] is None: start_ch[0] = ch
    if ch and start_ch[0] and os.environ.get("ONE_CHAPTER") and ch != start_ch[0]: out(f"LEFT: in {ch}, no more in {start_ch[0]}"); raise SystemExit(3)
def next_node(flow): lost(); r = _next(flow); state["at"] = f"{flow} {r[0]}"; together(); return r
rw.next_node = next_node
if __name__ == "__main__":
    for c in "AB":
        raw(c, rw.src("bot_prelude.lua")); print(c, pb.load(c)[:200], flush=True)
    mode("A", None); mode("B", "with")
    try: rc = rw.main(sys.argv)
    finally:
        for c in "AB": one(c, "PB.mode=nil PB.stop() PB.on=false return 1")
        print("SWEPT", sweep_use.turn[0], "FOUND", len(sweep_use.found)); [print("  ", o[:330]) for o in sweep_use.found]
        print("PLAYED", tally, "\nODD", len(odd)); [print("  ", o) for o in odd]
        for c in "AB": print(c, "notes:", raw(c, "return table.concat(PB.log, ' | ')")[1][-1500:])
