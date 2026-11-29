"""catchup_test.py (dev only): drop-in catch-up test with the two bot copies.

    python -I catchup_test.py <flow> <node> [<flow> <node> ...] [--timeout S] [--freeze S]

--freeze S: a SHORT drop instead of a restart: B's process is suspended for at least S s (its game stands still and
sends nothing, like a lost connection), A plays on meanwhile, then B is resumed where it was. Without it B restarts
from its last save (in the bot copies always the Chapter 1 save: saving is blocked there), i.e. a long catch-up.

1. Copy B drops out (its re8.exe is stopped, by PID).
2. Copy A, now the host, plays on alone: ff.py takes its story to the given flow/node(s).
3. Copy B drops back in (rejoin.py B: its last save, then the mod's join: coop8_join.lua).
4. Waits for B's "[coop8_join] join over" (or the timeout), then compares every story flow of A and B and prints
   each difference, plus B's join and catch-up log lines.
Exit code 0 = B ended on A's story everywhere.
"""
import os, re, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots
import start_pair as sp

PY = sys.executable


def suspend(pid, on):
    """Suspend / resume a whole process (ntdll NtSuspendProcess / NtResumeProcess). Only the bot copy's own pid."""
    import ctypes
    k32, nt = ctypes.windll.kernel32, ctypes.windll.ntdll
    h = k32.OpenProcess(0x0800, False, int(pid))         # PROCESS_SUSPEND_RESUME
    if not h:
        raise OSError("OpenProcess failed for pid %s" % pid)
    try:
        r = (nt.NtSuspendProcess if on else nt.NtResumeProcess)(h)
        if r != 0:
            raise OSError("Nt%sProcess: 0x%x" % ("Suspend" if on else "Resume", r & 0xFFFFFFFF))
    finally:
        k32.CloseHandle(h)


def flows(c):
    ok, text = v8bots.lua(c, "local t=coop8_story_flows() local s={} for k,v in pairs(t) do s[#s+1]=k..'='..tostring(v) end "
                             "return table.concat(s,' ')..' | '..tostring(coop8_current_chapter and coop8_current_chapter())", 20)
    if not ok:
        return None, None
    body, _, ch = text.partition(" | ")
    return dict(p.split("=") for p in body.split() if "=" in p), ch.strip()


def log_since(c, stamp, pattern):
    path = os.path.join(v8bots.COPIES[c], "re2_framework_log.txt")
    out = []
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            m = re.match(r"^\[(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d\.\d+)\]", line)
            if m and m.group(1) >= stamp and re.search(pattern, line):
                out.append(line.rstrip())
    return out


def main(argv):
    timeout, freeze = 900, None
    if "--timeout" in argv:
        i = argv.index("--timeout")
        timeout = int(argv[i + 1])
        argv = argv[:i] + argv[i + 2:]
    if "--freeze" in argv:
        i = argv.index("--freeze")
        freeze = int(argv[i + 1])
        argv = argv[:i] + argv[i + 2:]
    targets = argv[1:]
    if not targets or len(targets) % 2:
        print(__doc__); return 2
    pids = sp.copy_pids()
    if "A" not in pids or (freeze and "B" not in pids):
        print("need copy A running (and B, for --freeze)"); return 2
    b_down = "B" not in pids                       # B already down (e.g. it crashed): it just drops back in
    a0, ach0 = flows("A")
    b0, bch0 = (None, None) if b_down else flows("B")
    print(f"before: A {ach0} {a0}\n        B {bch0} {b0}")

    # 1. B drops out
    pid = sp.copy_pids().get("B")
    t_drop = time.time()
    if b_down:
        print(f"{time.strftime('%H:%M:%S')} B is already down")
    elif freeze:
        suspend(pid, True)
        print(f"{time.strftime('%H:%M:%S')} B frozen (pid {pid})")
    else:
        subprocess.run(["taskkill", "/PID", str(pid), "/F"], capture_output=True)
        print(f"{time.strftime('%H:%M:%S')} B stopped (pid {pid})")
    time.sleep(8)

    # 2. A plays on alone
    r = subprocess.run([PY, "-I", os.path.join(HERE, "ff.py")] + targets + ["--alone"], capture_output=True, text=True, timeout=1800)
    print(f"{time.strftime('%H:%M:%S')} A fast-forwarded: {(r.stdout or '').strip().splitlines()[-1:] or r.returncode}")
    a1, ach1 = flows("A")
    print(f"A now {ach1} {a1}")

    # 3. B drops back in
    stamp = time.strftime("%Y-%m-%d %H:%M:%S")
    if freeze:
        while time.time() - t_drop < freeze:
            time.sleep(1)
        suspend(pid, False)
        print(f"{time.strftime('%H:%M:%S')} B resumed after {time.time() - t_drop:.0f} s")
    else:
        r = subprocess.run([PY, "-I", os.path.join(HERE, "rejoin.py"), "B"], capture_output=True, text=True, timeout=1800)
        print(f"{time.strftime('%H:%M:%S')} B restarted: {(r.stdout or '').strip().splitlines()[-1:]}")

    # 4. wait for the join to end
    t0 = time.time()
    done = []
    while time.time() - t0 < timeout:
        done = log_since("B", stamp, r"\[coop8_join\] join over")
        if done or "B" not in sp.copy_pids():
            break
        time.sleep(5)
    print(f"{time.strftime('%H:%M:%S')} " + (done[0] if done else ("B is gone (crashed?)" if "B" not in sp.copy_pids() else f"no 'join over' in {timeout} s")))
    time.sleep(10)
    a2, ach2 = flows("A")
    b2, bch2 = flows("B")
    print(f"after:  A {ach2} {a2}\n        B {bch2} {b2}")
    diffs = []
    for name in sorted(set(a2 or {}) | set(b2 or {})):
        av, bv = (a2 or {}).get(name), (b2 or {}).get(name)
        if av != bv:
            rel = ""
            if av and bv and av.lstrip("-").isdigit() and bv.lstrip("-").isdigit():
                rel = " (B behind)" if int(bv) < int(av) else " (B ahead)"
            diffs.append(f"{name}: A={av} B={bv}{rel}")
    print("story differences: " + ("none" if not diffs else "\n  " + "\n  ".join(diffs)))
    print("B's join / catch-up lines:")
    for line in log_since("B", stamp, r"\[coop8_join\]|dropped|followed the friend|Exception occurred")[:60]:
        print("  " + line[12:24] + line[line.find("] [", 30) + 2:][:200])
    return 0 if done and not diffs else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
