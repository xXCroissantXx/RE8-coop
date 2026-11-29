"""perf_test.py (dev only): what the mod costs per frame, measured in copy A.

    python -I perf_test.py [seconds per phase, default 30]

Phase "on": the mod as it runs. Phase "off": every coop8 script paused (its generation number set to -1, so each
callback and hook returns at once; CoopNet.cs keeps running), then put back. In each phase: the frames seen by a
REFramework frame callback (count and average / worst frame time), the game process's CPU time, and Lua memory.
The copies are background windows, so the frame rate itself may be throttled; the on/off DIFFERENCE is the number.
"""
import os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots
import start_pair as sp

MODS = ["coop8_ghost", "coop8_story", "coop8_enemies", "coop8_world", "coop8_gimmicks", "coop8_revive", "coop8_menu",
        "coop8_weapons", "coop8_items", "coop8_goals", "coop8_carry", "coop8_join"]

TIMER = """
PERF = PERF or {}
if not PERF.hooked then
    PERF.hooked = true
    re.on_frame(function()
        local now = os.clock()
        if PERF.last and PERF.on then
            local d = now - PERF.last
            PERF.n = PERF.n + 1 PERF.sum = PERF.sum + d
            if d > PERF.max then PERF.max = d end
        end
        PERF.last = now
    end)
end
PERF.n, PERF.sum, PERF.max, PERF.on = 0, 0, 0, true
return "timer on"
"""
READ = """
PERF.on = false
collectgarbage("collect")
return string.format("%d %.6f %.6f %.0f", PERF.n, PERF.sum, PERF.max, collectgarbage("count"))
"""


def cpu_seconds(pid):
    out = subprocess.run(["powershell", "-NoProfile", "-Command", f"(Get-Process -Id {pid}).TotalProcessorTime.TotalSeconds"],
                         capture_output=True, text=True).stdout.strip()
    return float(out.replace(",", ".")) if out else 0.0


def phase(name, secs, pid):
    ok, r = v8bots.lua("A", TIMER, 15)
    c0, t0 = cpu_seconds(pid), time.time()
    time.sleep(secs)
    ok, r = v8bots.lua("A", READ, 15)
    c1, t1 = cpu_seconds(pid), time.time()
    n, s, mx, kb = r.split()
    n, s, mx = int(n), float(s), float(mx)
    avg = s / n * 1000 if n else 0
    cpu = (c1 - c0) / (t1 - t0) * 100
    print(f"{name:4s}: {n} frames, average {avg:.2f} ms, worst {mx * 1000:.1f} ms, game CPU {cpu:.0f}% of one core, Lua memory {int(kb) // 1024} MB")
    return avg, cpu


def each(secs, pid):
    """Pause one script at a time: the script whose pause saves the most is the expensive one."""
    base = phase("on", secs, pid)
    for m in MODS:
        ok, g = v8bots.lua("A", f"local g = {m}_gen {m}_gen = -1 return tostring(g)", 15)
        try:
            r = phase(m[6:], secs, pid)
        finally:
            v8bots.lua("A", f"{m}_gen = {g}" if g != "nil" else "return 1", 15)
        print(f"      pausing {m} saves {base[0] - r[0]:+.2f} ms per frame", flush=True)
    return 0


def main(argv):
    secs = int(argv[1]) if len(argv) > 1 and argv[1].isdigit() else 30
    pid = sp.copy_pids().get("A")
    if not pid:
        print("copy A isn't running"); return 2
    if "--each" in argv:
        return each(secs, pid)
    on = phase("on", secs, pid)
    ok, saved = v8bots.lua("A", "local o={} for _, m in ipairs({" + ",".join('"%s"' % m for m in MODS) + "}) do "
                                "o[#o+1]=m..'='..tostring(_G[m..'_gen']) _G[m..'_gen']=-1 end return table.concat(o,' ')", 15)
    print("paused: " + saved)
    try:
        off = phase("off", secs, pid)
    finally:
        restore = " ".join(f"{k}_gen={v}" for k, v in (p.split("=") for p in saved.split()) if v != "nil")
        ok, r = v8bots.lua("A", restore + " return 'restored'", 15)
        print(r)
    print(f"the mod costs about {on[0] - off[0]:+.2f} ms per frame and {on[1] - off[1]:+.0f}% of one CPU core")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
