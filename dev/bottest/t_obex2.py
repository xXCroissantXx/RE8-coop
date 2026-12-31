"""t_obex2.py (dev only, Chapter2_1, two games linked): a gate that is there twice (before / after a story step, one switched off): its bar opened in A opens in B. First with the fix off (must fail), then on"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from story_run import src, lua
S = src("snip/_obex_do.lua"); do = lambda c, t: lua(c, t)[1].strip()
st = lambda c, to="nil": do(c, f"OB={to} " + S)
for c in "AB": do(c, "TT=TT or coop8_gimmicks_twin_takes return 1")
res = {}
for fix in (False, True):
    for c in "AB": do(c, "coop8_gimmicks_twin_takes=" + ("TT" if fix else "function() return false end") + " return 1"); st(c, "'Closed'")
    time.sleep(4); print("fix", fix, "start", st("A"), "|", st("B"), flush=True); st("A", "'Open'"); time.sleep(7)
    a, b = st("A"), st("B"); res[fix] = "Open" in a and a == b; print("fix", fix, "after", a, "|", b, "same" if a == b else "DIFFERENT", flush=True)
print("T-OBEX2", "PASS" if res[True] and not res[False] else "FAIL", res)
