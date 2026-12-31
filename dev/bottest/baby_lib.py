"""baby_lib.py (dev only): helpers for House Beneviento's baby with two test games"""
import os, re, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from story_run import src, lua
sn = lambda n: src(os.path.join("snip", n))
LINE, HIDE, CRAWL = sn("_babyline.lua"), sn("_hide_me.lua"), sn("_crawl.lua")
def do(c, code, t=10): return (lua(c, code, t)[1].strip().splitlines() or [""])[-1]
def warp(c, x, y, z): do(c, "CRAWL_GO=nil return 1"); return do(c, f"return B.warp({x},{y},{z})")
def press(c, what): do(c, f"HIDE_PRESS='{what}' return 1"); return do(c, HIDE).split("|")[0]
def crawl(c, x, y, z, v=2.0): do(c, f"CRAWL_V={v} CRAWL_TO={{{x},{y},{z}}} return 1"); do(c, CRAWL)
def line(c): return do(c, LINE)
def hidden(c): return " HID" in line(c)
def into_locker(c, x, y, z):
    """put in it, and its door shut from inside (a walking test player is caught by the open door)"""
    for n in range(3):
        warp(c, x, y, z); time.sleep(1.0); press(c, "close"); time.sleep(2.2)
        if hidden(c): return True
    return False
def locker_bed(c): return into_locker(c, -282.15, -24.35, 15.48)
def locker_lab(c): return into_locker(c, -302.5, -22.95, 13.2)
def watch(sec, show=True, until=None):
    """[(t, {c: line})], printed when something but the place changes"""
    t0, last, out = time.time(), {}, []
    while time.time() - t0 < sec:
        d = {c: line(c) for c in "AB"}; t = time.time() - t0; out.append((t, d))
        for c in "AB":
            k = re.sub(r"-?\d+\.\d", "#", d[c])
            if show and k != last.get(c): last[c] = k; print(f"{t:5.1f} {c} {d[c]}", flush=True)
        if until and until(d): break
        time.sleep(0.25)
    if show:
        for c in "AB": print("  end", c, out[-1][1][c], flush=True)
    return out
def out_of_locker(c):
    """opened from inside and out"""
    r = press(c, "out"); time.sleep(1.5); return r
def free(c):
    """out of a grab (the test players can't die: it would hold them for good)"""
    do(c, "if coop8_enemies_end_grab then coop8_enemies_end_grab() end return 1")
def has(l): return "| " in l
def runs(l): return "| RUNS" in l
bad = []
def ok(what, v): print("PASS" if v else "FAIL", what, flush=True); v or bad.append(what)
def runner():
    """whose game runs it: "A", "B", or None"""
    d = {c: line(c) for c in "AB"}; r = [c for c in "AB" if runs(d[c])]; return r[0] if len(r) == 1 else None
def put(x, y, z):
    for c in "AB":
        do(c, f"BABY_AT={{{x},{y},{z}}} return 1")
        if do(c, sn("_put_baby.lua")) == "put": return c
