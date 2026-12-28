"""t_ch3122.py [lead] (both games in c03_1_Main 1000, two_ch3122.sh): the short chapter Chapter3_122 between Chris's and the last one. The host goes on
`lead` (its story pushed at 300, as if it had finished first); the guest must play its own end and reach Chapter3_2 by itself: never pulled out of it."""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from story_run import src, lua
for c in "AB":
    for f in ("bot_prelude.lua", "story_lib.lua"): lua(c, src(f))
Q = """local p = B.player() local q = p and p:call('get_Transform'):call('get_Position') local f = {}
for n, v in pairs(coop8_story_flows() or {}) do if n:find('_Main') then f[#f + 1] = n:sub(1, -6) .. '=' .. tostring(v) end end table.sort(f)
return string.format('%s | %s | %s | %s', tostring(coop8_current_chapter()), table.concat(f, ' '), q and string.format('%.0f %.0f %.0f', q.x, q.y, q.z) or '-', tostring(coop8_story_cut_now()))"""
lead, t0, pushed, last, there = "lead" in sys.argv, time.time(), 0, {}, {}
while time.time() - t0 < 480 and len(there) < 2:
    for c in "AB":
        r = lua(c, Q)[1].strip()
        key = r.split(" | ")[:2] + [r.split(" | ")[3].split(" ")[0]]
        if key != last.get(c): print("%5.0f %s %s" % (time.time() - t0, c, r), flush=True)
        last[c] = key
        if "c03_2=" in r and "c03_2=0" not in r and "c03_122" not in r: there.setdefault(c, time.time() - t0)
    a = last["A"][1]
    if "c03_1=1000" in a and not pushed & 1: pushed |= 1; print("push", lua("A", 'return SR.send_next("c03_1_Main")')[1].strip(), flush=True)
    if lead and "c03_122=300" in a and "c03_122=300" in last["B"][1] and not pushed & 2: pushed |= 2; time.sleep(3); print("push the host on", lua("A", 'return SR.send_next("c03_122_Main")')[1].strip(), flush=True)
    time.sleep(1.5)
log = open(r"C:\RE8-coop-test\re2_framework_log.txt", encoding="utf-8", errors="replace").read()
pulled = [l for l in log.splitlines() if "c32e103_10" in l and "moved to the friend" in l]
ok = len(there) == 2 and not pulled
print("CH3122", "PASS" if ok else "FAIL", {c: round(t) for c, t in there.items()}, "in the last chapter; taken out of its own:", len(pulled))
