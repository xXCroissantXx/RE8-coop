"""t_down_handover.py (dev test, two bots, lycans.py's lycans): a player goes down: the standing player's game runs the
lycans, however far off it stands (2026-12-15; before, they stayed with the downed player's game).
Any village save (slot 3). A stands among the lycans, B parks 20 m off, so A's game runs the lycans near A. A is put down (a game over asked for: the mod refuses it and A goes down).
PASS: A's game runs some before; within 3 s of the down B's game runs every one of those still alive and not holding A in
a grab, A's follows them, and it stays so for 5 s more; then B walks up, A gets up, and B's game knows it.

    python -I t_down_handover.py
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import lycans  # noqa: E402
import v8bots  # noqa: E402


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


# id:state for each live lycan out here: run (this game's AI), copy (the friend's), held (an event drives it)
WHO = """local o = {}
for id, e in pairs(coop8_enemies.tracked) do
  local ok, p = pcall(function() return e.go:call('get_Transform'):call('get_Position') end)
  if ok and p and p.y > -90 and not e.dead and id:find('Barn_01/', 1, true) then
    local l0 = e.go:call('getComponent(System.Type)', sdk.typeof('via.motion.Motion')):call('getLayer', 0)
    local pp = coop8_enemies.puppets[id]
    local held = l0:call('get_Jacked') == true or (pp and pp.ep_buf ~= nil)
    o[#o + 1] = id .. '=' .. (held and 'held' or (pp and 'copy' or 'run'))
  end
end
return table.concat(o, ' ')"""


def who(c):
    return dict(x.split("=") for x in lua(c, WHO).split() if "=" in x)


lycans.up(lua)
mine = []
for _ in range(40):
    time.sleep(1)
    a, b = who("A"), who("B")
    mine = [i for i in a if a[i] == "run" and b.get(i) == "copy"]
    if len(mine) >= 2:
        break
print("A runs, B follows: %d %s" % (len(mine), mine))
if not mine:
    print("SKIP no lycan that A runs and B follows")
    sys.exit(3)
print(lua("A", """B.god_off()
local m = sdk.get_managed_singleton('app.GameOverManager')
m:call('requestGameOver') return 'down: ' .. tostring(coop8_revive.downed)"""))
t0, took = time.time(), None
bad = list(mine)
while time.time() - t0 < 6:
    time.sleep(0.25)
    a, b = who("A"), who("B")
    bad = [i for i in mine if i in a and i in b and a[i] != "held" and b[i] != "held" and not (a[i] == "copy" and b[i] == "run")]
    if not bad:
        took = time.time() - t0
        break
print("B runs all of them after %s s; not handed over: %s" % ("%.1f" % took if took else "-", bad))
flips = 0
if took:
    for _ in range(10):
        time.sleep(0.5)
        a, b = who("A"), who("B")
        flips += len([i for i in mine if i in a and i in b and a[i] == "run"])
heard = lua("B", "return tostring(coop8_enemies.friend_down_t)")
p = lua("A", "local p = B.player():call('get_Transform'):call('get_Position') return string.format('%.2f %.2f %.2f', p.x, p.y, p.z)").split()
lua("B", "return tostring(B.warp(%s + 1.0, %s, %s))" % tuple(p))
up = False
for _ in range(20):
    time.sleep(0.5)
    if lua("A", "return tostring(coop8_revive.downed)") == "false":
        up = True
        break
time.sleep(1)
known = lua("B", "return tostring(coop8_enemies.friend_down_t)")
print(lua("A", "return B.god_on()"), "up:", up, "B's mark:", known)
rows = [("handed over within 3 s", took is not None and took <= 3), ("stays so 5 s (A ran one %d times)" % flips, flips == 0 and took is not None),
        ("A up", up), ("B heard down, then up", heard not in ("nil", "") and known == "nil")]
for n, ok in rows:
    print(("ok   " if ok else "BAD  ") + n)
print("PASS" if all(ok for _, ok in rows) else "FAIL")
