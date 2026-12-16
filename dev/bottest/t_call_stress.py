"""t_call_stress.py <copy> <job[:times[:gap]]>... (dev test, one bot in play, nothing saved): the mod's game-changing calls repeated
hundreds of times from where the mod makes them (snip/call_stress.lua). One bag change had looked fine for weeks; a hundred crashed the
game (2026-12-15). After a crash the copy is started again (slot 3) and the next job runs."""
import os, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hwlib import *
C = sys.argv[1]
def up(): return C in sp.copy_pids() and lua(C, "return 'up'", 15) == "up"
def restart():
    """the copy started afresh at slot 3; one hung at its start (REFramework suspending threads, 2026-12-15) is closed by its own pid"""
    for _ in range(4):
        pid = sp.copy_pids().get(C)
        if pid:
            subprocess.run(["taskkill", "/PID", str(pid), "/F"], capture_output=True); time.sleep(4)
        try:
            subprocess.run([sys.executable, "-I", os.path.join(HERE, "start_nokeys.py"), C, "--slot=3"], capture_output=True, timeout=130)
        except subprocess.TimeoutExpired:
            continue
        time.sleep(12)
        if up(): return True
    return False
for spec in sys.argv[2:]:
    job, times, gap = (spec.split(":") + ["400", "2"][max(0, len(spec.split(":")) - 1):])[:3]
    if not up():
        if not restart(): check(job, False, "the copy doesn't start"); break
    r = lua(C, f"CALL, MAX, GAP = '{job.split('/')[0]}', {times}, {gap} " + os.environ.get("CST_SET", "") + " " + snip("call_stress.lua"))
    n, end = "?", time.time() + int(times) * int(gap) / 60 * 3 + 40
    while time.time() < end and r == "go":
        time.sleep(1)
        if C not in sp.copy_pids(): break
        x = lua(C, "local s = {} for k, v in pairs(CST.S) do if type(v) == 'number' then s[#s + 1] = k .. '=' .. v end end table.sort(s) return CST.n .. ' ' .. CST.bad .. ' ' .. table.concat(s, ' ') .. ' ' .. tostring(CST.err or '')", 15)
        if x[:1].isdigit(): n = x
        if n.split()[0] == times: break
    time.sleep(6)
    ok = up()
    check(f"{job} x{times}", ok and n.split()[0] == times and n.split()[1] == "0", f"{r}; done {n[:200]}" + ("" if ok else " THE GAME IS GONE"))
done("TCS")
