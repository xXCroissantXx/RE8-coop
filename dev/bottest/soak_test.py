"""soak_test.py (dev only): both copies together for a long time, with drops, to catch slow trouble.

    python -I soak_test.py [minutes, default 90] [--every M, default 10]

Every M minutes: a SHORT drop (copy B frozen 45 s, catchup_test.py --freeze, A moves on 0 steps) and, every third
time, a LONG one (B restarted from its save). Before each drop it records, for both copies: alive, memory (working
set and private bytes), Lua memory (collectgarbage("count")), the number of mod error lines in the log, and the
join role. Prints a table at the end; exit code 1 if a copy died or memory kept climbing.
"""
import os, re, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots
import start_pair as sp

PY = sys.executable
ERR = re.compile(r"\[coop8_\w+\] .*(error|Error)|Exception occurred")


def mem_mb(pid):
    out = subprocess.run(["powershell", "-NoProfile", "-Command",
                          f"$p=Get-Process -Id {pid}; '{{0}} {{1}}' -f [int]($p.WorkingSet64/1MB),[int]($p.PrivateMemorySize64/1MB)"],
                         capture_output=True, text=True).stdout.split()
    return (int(out[0]), int(out[1])) if len(out) == 2 else (0, 0)


def errors(c):
    path = os.path.join(v8bots.COPIES[c], "re2_framework_log.txt")
    with open(path, encoding="utf-8", errors="replace") as f:
        return sum(1 for line in f if ERR.search(line))


def sample(c):
    pid = sp.copy_pids().get(c)
    if not pid:
        return {"alive": False}
    ws, priv = mem_mb(pid)
    ok, r = v8bots.lua(c, 'collectgarbage("collect") return string.format("%.0f %s", collectgarbage("count"), '
                          'tostring(coop8_join_role and coop8_join_role()))', 15)
    lua_kb, role = (r.split() + ["?", "?"])[:2] if ok else ("?", "?")
    return {"alive": True, "ws": ws, "priv": priv, "lua": lua_kb, "role": role, "err": errors(c)}


def main(argv):
    minutes = int(argv[1]) if len(argv) > 1 and argv[1].isdigit() else 90
    every = int(argv[argv.index("--every") + 1]) if "--every" in argv else 10
    rows, t0, n = [], time.time(), 0
    while time.time() - t0 < minutes * 60:
        n += 1
        a, b = sample("A"), sample("B")
        rows.append((time.strftime("%H:%M"), a, b))
        print(f"{rows[-1][0]} A {a}  B {b}", flush=True)
        if not a.get("alive"):
            print("copy A died: stopping"); break
        time.sleep(every * 60)
        if not sp.copy_pids().get("A"):
            continue
        long_drop = n % 3 == 0 or not sp.copy_pids().get("B")
        cmd = [PY, "-I", os.path.join(HERE, "catchup_test.py"), "c02_1_Main", "1800"] + ([] if long_drop else ["--freeze", "45"])
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=1800)
        last = [l for l in r.stdout.splitlines() if "join over" in l or "no 'join over'" in l or "gone" in l]
        print(f"  {'long' if long_drop else 'short'} drop: exit {r.returncode}; {last[-1][-110:] if last else '-'}", flush=True)
    rows.append((time.strftime("%H:%M"), sample("A"), sample("B")))
    print("\ntime   A: MB(ws/priv) lua KB err   B: MB(ws/priv) lua KB err")
    for t, a, b in rows:
        f = lambda s: (f"{s['ws']}/{s['priv']} {s['lua']:>6} {s['err']:>4} {s['role']}" if s.get("alive") else "DEAD")
        print(f"{t}  {f(a):34s} {f(b)}")
    alive_a = [r[1] for r in rows if r[1].get("alive")]
    climb = len(alive_a) >= 3 and all(alive_a[i + 1]["priv"] > alive_a[i]["priv"] + 50 for i in range(len(alive_a) - 1))
    print("A's memory climbed every round: " + ("YES" if climb else "no"))
    return 1 if climb or not rows[-1][1].get("alive") else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
