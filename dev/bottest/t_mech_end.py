"""t_mech_end.py (right after t_mech.py passed): Heisenberg on foot, down to his last bit; his finale plays, and both players go on in the
story together. (His health is set near the end: the shooting itself is t_mech.py's.)"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip, check, done  # noqa: E402
S, FORM = snip("_mech_state.lua"), snip("_form.lua")
ID = "c02_7_EnemySet_boss/em1310_SpawnInfo"
NEAR = f"local e=coop8_enemies.tracked['{ID}'] e.hp,e.target=500,nil e.dc:call('setHealth(System.Single, System.Single)',500.0,e.dc:call('get_maxHealth')) return 'near the end'"
LAST = f"local e=coop8_enemies.tracked['{ID}'] e.hit_ours_t=os.clock() return tostring(pcall(e.dc.call,e.dc,'setHealth(System.Single, System.Single)',1.0,e.dc:call('get_maxHealth')))"
WHO = f"return tostring(coop8_enemies.puppets['{ID}']==nil)"
run = "A" if lua("A", WHO) == "true" else "B"
who = run if "own" in sys.argv else ("B" if run == "A" else "A")
print("runs him:", run, "last hit by", who, [lua(c, NEAR) for c in "AB"], lua(who, LAST))
t0, last = time.time(), None
step = {}
while time.time() - t0 < 80:
    k = tuple(" ".join(lua(c, S).split()[:6]) + " | " + " ".join(w for w in lua(c, FORM).split() if w[:4] in ("form", "act=", "hp=1", "hp=0", "copy", "jack", "off=")) for c in "AB")
    if k != last: print("%5.1f A %s\n      B %s" % (time.time() - t0, *k), flush=True); last = k
    step = {c: k[i].split()[0] for i, c in enumerate("AB")}
    if all(s in ("350", "400") for s in step.values()): break
    time.sleep(1)
if not all(s in ("350", "400") for s in step.values()):      # stuck: what his AI waits for, in both games
    for c in "AB":
        for f in ("_ext_task.lua", "_grabs.lua", "_goals.lua"): print("--", c, f, "\n", lua(c, snip(f))[:2500])
        print("--", c, "act", " ".join(l for l in lua(c, snip("_act_look.lua")).splitlines() if any(k in l for k in ("CurrentAction:", "NextAction:", "IsActionEnd", "ActiveTimer", "RequestList"))))
check("the story went on in both games", all(s in ("350", "400") for s in step.values()), step)
time.sleep(5)
p = {c: [float(v) for v in lua(c, "local p=B.player():call('get_Transform'):call('get_Position') return p.x..' '..p.y..' '..p.z").split()] for c in "AB"}
print("places", p, {c: lua(c, "return tostring(coop8_story_flows().c02_7_Main)") for c in "AB"})
GONE = f"local l=coop8_enemies.live['{ID}'] local i=l and l.info:call('get_spawnInstance') return tostring(not i or i:call('get_DrawSelf')==false)"
for c in "AB": check(c + ": he's gone", lua(c, GONE) == "true")
for c in "AB": check(c + ": in play or in the next scene, not stuck", lua(c, "return tostring(B.player()~=nil)") == "true")
done("MECH_END")
