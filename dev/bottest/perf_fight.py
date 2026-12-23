"""perf_fight.py (dev only): what the mod costs per frame in a lycan fight, both games (two games linked, slot 3: suite_setup.sh).

    python -I -X utf8 perf_fight.py [seconds, default 20] [deep]      both games' scripts are run again, timed (profile.py; deep: A's by
                                                                      function, profile_deep.py); restart the games after
"""
import os, shutil, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
import lycans  # noqa: E402
import importlib.util
_s = importlib.util.spec_from_file_location("coop_profile", os.path.join(HERE, "profile.py"))
prof = importlib.util.module_from_spec(_s)
_s.loader.exec_module(prof)

COUNT = "local n, c = 0, 0 for id, e in pairs(coop8_enemies.tracked) do if not e.dead then n = n + 1 if coop8_enemies.puppets[id] then c = c + 1 end end end return n .. ' alive, ' .. c .. ' of them copies, scans ' .. tostring(coop8_enemies.scans)"


def lua(c, code, t=20):
    ok, r = v8bots.lua(c, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


secs, deep = int(sys.argv[1]) if len(sys.argv) > 1 else 20, "deep" in sys.argv
if deep:
    import profile_deep as pd
shipped = os.path.join(HERE, "..", "..", "reframework", "autorun")
names = sorted(f[:-4] for f in os.listdir(shipped) if f.startswith("coop8_") and f.endswith(".lua"))
for c in "AB":
    dst = os.path.join(v8bots.COPIES[c], "reframework", "data", "prof")
    os.makedirs(dst, exist_ok=True)
    for n in names:
        shutil.copy(os.path.join(shipped, n + ".lua"), os.path.join(dst, n + ".lua"))
    if deep and c == "B":
        continue
    r = lua(c, (pd if deep else prof).SETUP.replace("NAMES", ",".join('"%s"' % n for n in names)), 60)
    print(c, "timed scripts:", "ERROR " + r if "ERROR" in r or "LOAD" in r else "ok", flush=True)
time.sleep(6)
for c in "AB":
    lua(c, lycans.snip("lyc_pool.lua"))
    lua(c, lycans.QUIET + "return B.god_on()")
time.sleep(2)
for c, x in (("A", -30.0), ("B", -10.0)):
    lua(c, "return B.warp(%f, -44.8, 160.0)" % x)
time.sleep(3)
for _ in range(3):
    print("out:", lua("A", lycans.snip("lyc_out.lua"))[:100], flush=True)
    time.sleep(8)
    if int(lua("B", COUNT).split()[0] if lua("B", COUNT)[0].isdigit() else 0) >= 3:
        break
if deep:
    lua("A", pd.START)
    time.sleep(secs)
    print(lua("A", pd.READ))
    sys.exit(0)
for c in "AB":
    lua(c, prof.START)
    print(c, lua(c, COUNT))
time.sleep(secs)
for c in "AB":
    r = lua(c, prof.READ)
    head, per = r.split("per script:")
    print("==", c, lua(c, COUNT))
    print("\n".join(head.splitlines()[:14]))
    print("\n".join(per.splitlines()[1:7] + per.splitlines()[-1:]))
