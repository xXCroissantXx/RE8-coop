"""t_moreau.py (two bots, fresh.sh first): Moreau's fight (Chapter2_4: the main story to 1200, then c02_4_Sub_BossBattle, stepped until he is out),
beaten by both players in normal hits (t_phases.play_out).   RESUME=1: from where both games stand"""
import os, re, sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from t_boss import *  # noqa: F401,F403
import t_phases
MAIN, SUB = "c02_4_Main", "c02_4_Sub_BossBattle"
def flows(c): return dict(re.findall(r"(c02_4\w+)=(\d+)", lua(c, "local o={} for k,v in pairs(coop8_story_flows()) do o[#o+1]=k..'='..tostring(v) end return table.concat(o,' ')")))
OUT = """coop8_enemies.validate(os.clock()) local o = {} for id, e in pairs(coop8_enemies.tracked) do if id:find('em130') then pcall(function()
  local p = e.go:call('get_Transform'):call('get_Position') o[#o + 1] = string.format('%s,%s,%.0f,%.0f,%.0f,%s', id, tostring(e.go:call('get_DrawSelf')), p.x, p.y, p.z, tostring(e.dc:call('get_health'))) end) end end return table.concat(o, ' ')"""
def out(c): return {q[0]: q[1:] for q in (w.split(",") for w in lua(c, OUT).split()) if len(q) == 6}
def ready(c): return [i for i, q in out(c).items() if q[0] == "true" and float(q[2]) > -90]
def busy(): return any(lua(c, "return tostring(coop8_event_running(os.clock()) == true or coop8_in_play() ~= true)") == "true" for c in "AB")
if __name__ == "__main__":
    before = saves()
    if not check("both games in Chapter2_4", bool(os.environ.get("RESUME")) or meet("Chapter2_4")): raise SystemExit(1)
    for c in "AB": lua(c, open("story_lib.lua", encoding="utf-8").read())
    t, last, hold = time.time(), None, 0
    while time.time() - t < 330:
        f = flows("B"); now = (f.get(MAIN), f.get(SUB))
        if now != last: print(f"  {time.time() - t:4.0f} s main {now[0]} fight {now[1]}, A {flows('A').get(SUB)}; out B {out('B')} A {out('A')}", flush=True); last = now
        if int(f.get(SUB) or 0) > 0 and ready("A") and ready("B") and not busy(): break
        if busy(): lua("B", "return tostring(coop8_skip_scene('bot'))"); time.sleep(2); continue
        if time.time() - hold > (3 if int(f[MAIN]) < 1200 else 12): lua("B", f'return SR.send_next("{MAIN if int(f[MAIN]) < 1200 else SUB}")'); hold = time.time()
        time.sleep(2)
    print("  out: A", out("A"), "B", out("B"), flush=True)
    both_out = sorted(set(ready("A")) & set(ready("B")))
    if check("he is out in both games", both_out, (flows("B"), flows("A"))):
        for c in "AB": lua(c, "return B.god_on()")
        i = both_out[0]; q = out("B")[i]; go((float(q[1]), float(q[2]), float(q[3]))); time.sleep(5)
        t_phases.play_out("moreau", i, SUB)
        time.sleep(15); print("  story after:", flows("A"), flows("B"))
        check("his story is the same in both", flows("A").get(SUB) == flows("B").get(SUB), (flows("A").get(SUB), flows("B").get(SUB)))
    check("both games run", alive_now()); check("saves unchanged", saves() == before)
    sys.exit(done("MOREAU"))
