"""rec18_look.py <recordings of _rec18.lua>... (dev): each requestSpawn on a spot that is out or coming out (the game loses the body then), and who asked: the mod's
log line within 0.1 s, the test (its five requestSuspend in the same moment), or the game's own story"""
import re, sys
for f in sys.argv[1:]:
    st, sus, n = {}, {}, 0
    print("==", f)
    for l in open(f, encoding="utf-8"):
        m = re.match(r"(\S+) ([\d.]+) (.*)", l.rstrip())
        if not m: continue
        hh, t, r = m[1], float(m[2]), m[3].replace("c10_2_5_EnemySet_02/em1800_SpawnInfo_", "#")
        if (x := re.match(r"(\S+): (\w+)Hash spawned", r)): st[x[1]] = (x[2], t)
        elif "requestSuspend" in r: sus.setdefault(round(t, 1), []).append(r.split()[-1])
        elif (x := re.match(r"\s*call requestSpawn (\S+)", r)):
            s, at = st.get(x[1], ("?", t))
            if s in ("SpawnWait", "SpawnSetup", "FinishWait", "Spawn"): print(f"  {hh} {t:.2f} asked {x[1]} while {s} for {t - at:.1f} s; suspended just before: {sus.get(round(t, 1))}")
