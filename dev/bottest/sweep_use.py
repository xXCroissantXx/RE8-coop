"""sweep_use.py (dev only): everything that can be used round the players, used by the bots with real presses, turn by turn (A, B, A ...), and both games compared after each:
    USED  who thing | what it did there (A's trees round it before -> after)
    DIFF  the two games disagree about it 4 s after (and again 6 s after that): the trees that do
    STUCK the bot can't do anything afterwards
Doors, the typewriter and the Duke are left alone. Used by play_walk.py (SWEEP=<things a stop>), or alone on two linked games:   python -I sweep_use.py [radius] [how many]"""
import os, re, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pb
from v8bots import lua as _lua
HERE = os.path.dirname(os.path.abspath(__file__))
SKIP = re.compile(r"ypewriter|Duke|Merchant|SavePoint|InsertIn")
done, turn, found = set(), [0], []
def one(c, code, t=10):
    ok, s = _lua(c, code, t); return s.strip().splitlines()[-1] if ok and s.strip() else ""
def many(c, code, t=12):
    ok, s = _lua(c, code, t); return [l for l in s.strip().splitlines() if l] if ok else []
TREES = open(os.path.join(HERE, "snip", "_treesat.lua"), encoding="utf-8").read()
def things(c, r):
    o = []
    for l in many(c, f"local o={{}} for _,t in ipairs(PB.things({r})) do o[#o+1]=table.concat({{t.key,t.name,t.kind,string.format('%.2f',t.x),string.format('%.2f',t.y),string.format('%.2f',t.z),string.format('%.1f',t.d)}},'\\t') end return table.concat(o,'\\n')"):
        f = l.split("\t")
        if len(f) == 7: o.append((f[0], f[1], f[2], float(f[3]), float(f[4]), float(f[5]), float(f[6])))
    return o
OWN = re.compile(r"^(pl\d|ri\d|wp\d|ch\d|em\d|Sensor|FindPlayer|GimmickMapMarker|SwitchPush|ElvControl|sm80_348|apn_|snd_|trg_)|Outside|CameraZoom|<InteractEvent")   # (InteractEvent: the hands' and props' own animation of whoever uses it)
def trees(c, x, y, z, r=2.6):
    o = {}
    for l in many(c, f"TA={{{x},{y},{z},{r}}} " + TREES):
        f = [v.strip() for v in l.split(" | ")]
        if len(f) == 3 and not OWN.search(f[0]): o.setdefault(f[0], []).append(f[1] + ("" if "true" in f[2] else " (off)"))
    return {k: sorted(v) for k, v in o.items()}
def idle(c, sec=20):
    t0 = time.time(); s = ""
    while time.time() - t0 < sec:
        s = pb.say(c)
        if s.startswith(("idle", "walk")): return True, s
        time.sleep(.6)
    return False, s
def use(c, t, sec=9):
    find = f"for _,t in ipairs(PB.things(60,true)) do if t.key=='{t[0]}' then PB.did=nil PB.on=true PB.stop() PB.mode=nil PB.aim=nil "
    if one(c, find + "PB.use(t) return 'goes' end end return 'gone'") != "goes": return "gone"
    t0 = time.time(); s = ""; far = None
    while time.time() - t0 < sec + t[6] * 0.8:
        time.sleep(.5); s = pb.say(c); m = re.search(r"did=(\S+)", s)
        if m and m.group(1) != "nil": break
        if "res=no way" in s or "res=stuck" in s: break
    if "did=used" in s or "did=pressed" in s: return "walked, " + re.search(r"did=(\S+)", s).group(1)
    # couldn't walk there: put where one could stand, then used by hand
    one(c, "PB.stop() PB.using=nil return 1")
    at = one(c, find + "local s=PB.spot(t) if not s then return 'no spot' end B.warp(s.x,s.y+0.05,s.z) return 'put' end end return 'gone'")
    if at != "put": return at
    time.sleep(1.2); one(c, find + "PB.use(t) return 1 end end return 0"); t0 = time.time()
    while time.time() - t0 < 9:
        time.sleep(.5); s = pb.say(c); m = re.search(r"did=(\S+)", s)
        if m and m.group(1) != "nil": return "put there, " + m.group(1)
    one(c, "PB.stop() PB.using=nil return 1"); return "put there, no prompt"
def sweep(where="", r=25, most=10, out=print):
    n = 0
    for _ in range(most):
        who = "AB"[turn[0] % 2]
        l = [t for t in things("A", r) if t[0] not in done and not SKIP.search(t[1])]
        if not l: break
        t = l[0]; done.add(t[0]); turn[0] += 1; n += 1
        x, y, z = t[3:6]; pre = {c: trees(c, x, y, z) for c in "AB"}
        if who == "B":
            p = one("A", "local p=B.player():call('get_Transform'):call('get_Position') return string.format('%.2f,%.2f,%.2f',p.x,p.y+0.05,p.z)")
            q = one("B", "local p=B.player():call('get_Transform'):call('get_Position') return string.format('%.2f,%.2f,%.2f',p.x,p.y,p.z)")
            try: far = sum((a - b) ** 2 for a, b in zip(map(float, p.split(",")), map(float, q.split(",")))) ** .5
            except ValueError: far = 0
            if far > 15: one("B", f"B.warp({p}) return 1"); time.sleep(1.5)
        did = use(who, t); ok, s = idle(who); time.sleep(3.5)
        a, b = trees("A", x, y, z), trees("B", x, y, z); me, pm = (a, pre["A"]) if who == "A" else (b, pre["B"])
        ch = "; ".join(f"{k.split('@')[0]} {'/'.join(pm.get(k, ['-']))} -> {'/'.join(v)}" for k, v in me.items() if pm.get(k) != v)
        out(f"USED {who} {t[1][:70]} @{x:.1f},{y:.1f},{z:.1f} | {did} | {ch[:300]}")
        if not ok: found.append(f"STUCK {who} after {t[1]}: {s[:120]}"); out(found[-1])
        def differ(a, b): return {k: (a.get(k), b.get(k)) for k in set(a) | set(b) if a.get(k) != b.get(k) and not (pre["A"].get(k) != pre["B"].get(k) and a.get(k) == pre["A"].get(k) and b.get(k) == pre["B"].get(k))}
        d = differ(a, b)
        if d and did not in ("gone", "no spot"):
            time.sleep(6); d2 = differ(trees("A", x, y, z), trees("B", x, y, z)); d = {k: v for k, v in d2.items() if k in d}
            for k, v in d.items():
                f = f"DIFF {who} used {t[1][:60]}: {k}: A {v[0]} B {v[1]}"; found.append(f); out(f[:330])
        for c in "AB": one(c, "PB.stop() PB.using=nil return 1")
    return n
if __name__ == "__main__":
    for c in "AB": print(c, pb.load(c)[:120])
    r = float(sys.argv[1]) if len(sys.argv) > 1 else 25
    sweep("here", r, int(sys.argv[2]) if len(sys.argv) > 2 else 12)
    print("SWEPT", turn[0], "FOUND", len(found))
