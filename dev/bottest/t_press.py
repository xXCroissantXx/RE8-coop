"""t_press.py (two bots, `suite_setup.sh` first): player collision, live. A jogs straight at B standing in the village square: stopped at arm's
length, let through after 2 s; an uncuffed run beside; off (setting / crouch) it walks straight through; a wall behind us keeps us out of it."""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip, check, done  # noqa: E402
X, Y, Z = 11.8, -35.0, 86.0
def run(run_for, frm=-3.0, to=5.0, jog=True, pre="", dz=0.0):
    lua("B", f"BOT_WALK.follow2=false BOT_WALK.on=false return B.warp({X},{Y},{Z})"); lua("A", "BOT_WALK.follow2=false BOT_WALK.target=nil BOT_WALK.on=false " + pre + f" return B.warp({X+frm},{Y},{Z+dz})")
    time.sleep(2.5)
    at = [float(v) for v in lua("B", "local p=B.player():call('get_Transform'):call('get_Position') return p.x..' '..p.y..' '..p.z").split()]
    lua("A", f"PRESS_AT={{{at[0]},{at[2]}}} " + snip("_press_log.lua"))
    lua("A", f"BOT_WALK.target={{px={X+to},py={Y},pz={Z+dz},qx=0,qy=0,qz=0,qw=1}} BOT_WALK.no_stuck=true BOT_WALK.force_run={str(jog).lower()} BOT_WALK.follow2=true return 1")
    time.sleep(run_for)
    r = [tuple(float(v) for v in l.split(",")) for l in lua("A", "BOT_WALK.follow2=false BOT_WALK.on=false BOT_WALK.target=nil BOT_WALK.no_stuck=nil PRESS_GEN=PRESS_GEN+1 return table.concat(PRESS_LOG,string.char(10))").split("\n") if l.count(",") == 4]
    b = [float(v) for v in lua("B", "local p=B.player():call('get_Transform'):call('get_Position') return p.x..' '..p.y..' '..p.z").split()]
    return r, at, b
for c in "AB":
    if lua(c, "return tostring(BOT_WALK ~= nil)") != "true": lua(c, snip("bot_walk.lua"))
    lua(c, "coop8_press_collide=true return 1")
r, at, b = run(7)
if not r: raise SystemExit("FAIL nothing recorded: the walker isn't loaded")
held = [q for q in r if q[1] < 0.75 and q[4] == 0]
print("least", min(q[1] for q in r), "held", len(held), "from", r[0][2], "to", r[-1][2])
check("stopped at arm's length", len(held) > 10 and min(q[1] for q in held) > 0.5, min((q[1] for q in held), default=None))
check("held at most about 2 s (he slides around, or is let through)", held and held[-1][0] - held[0][0] < 3.2, held and round(held[-1][0] - held[0][0], 2))
check("then through", r[-1][2] > 1.0, r[-1][2])
check("B wasn't moved", abs(b[0] - at[0]) + abs(b[2] - at[2]) < 0.75, (at, b))
hop = max(abs(y[2] - x[2]) for x, y in zip(r, r[1:])); check("no jumps", hop < 0.35, hop)
lua("A", "coop8_press_collide=false return 1")
r, _, _ = run(3); check("switched off: straight through", min(q[1] for q in r) < 0.35, min(q[1] for q in r))
lua("A", "coop8_press_collide=true return 1")
r, _, _ = run(3.5, dz=0.5); check("brushing past a shoulder", r[-1][2] > 1.0, (round(min(q[1] for q in r), 2), r[-1][2]))
done("PRESS")
