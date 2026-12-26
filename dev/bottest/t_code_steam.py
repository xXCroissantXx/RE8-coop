"""t_code_steam.py (dev test, both games at the main menu, the real Steam): A hosts a session with a code; Steam gives it to a search for its
code and to no other. (Both copies are one Steam account: B's list leaves A's own session out, so Steam's own count, raw, is what counts.)"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import subprocess, v8bots  # noqa: E402
good = n = 0
def lua(c, s): return str(v8bots.lua(c, s, 10)[1]).strip()
def check(w, ok, seen=""):
    global good, n
    n += 1; good += bool(ok); print(("PASS " if ok else "FAIL ") + w, seen, flush=True)
def raw(cmd):
    lua("B", f"coop8_net_command('{cmd}') return 1"); t = time.time(); time.sleep(1.2)
    while time.time() - t < 12:
        h = lua("B", "return (fs.read('coopnet_sessions.txt') or ''):match('[^\\r\\n]+') or '-'")
        if h.startswith("find=done"): return int(h.split("raw=")[1])
        time.sleep(.4)
    return h
for c in "AB": lua(c, "coop8_session_fake, coop8_sessions_fake = nil, nil return 1")          # (left by the tests with made-up sessions)
lua("A", "coop8_net_command('session host code') return 1")
for _ in range(40):
    time.sleep(.4); st = lua("A", "local s = coop8_session() return s.state .. ' ' .. s.type .. ' ' .. tostring(s.code)")
    if st.startswith("hosting"): break
check("hosting with a code", st.startswith("hosting code ") and len(st) == 17, st)
code = st.split()[-1]; time.sleep(2)
plain = raw("session find"); r = raw("session find " + code); other = raw("session find " + ("1000" if code != "1000" else "1001"))
check("found by its code", r == 1, r); check("not by another", other == 0, other); check("a plain search", isinstance(plain, int), plain)
if len(sys.argv) > 1: time.sleep(3); subprocess.run([sys.executable, "-I", "winshot.py", "A", sys.argv[1], "1.0"], capture_output=True)
lua("A", "coop8_net_command('session leave') return 1"); time.sleep(2)
check("gone with the session", raw("session find " + code) == 0)
print("TCS %d/%d" % (good, n))
