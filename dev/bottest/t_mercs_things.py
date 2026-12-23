"""t_mercs_things.py (dev test, 2026-12-22): a time orb counts for both, once; ability orbs and money are each player's own.
Both copies in one run, or: python -I t_mercs_things.py start; restart: the stage again; gap=<s between the two hits>"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mercslib import *  # noqa: E402,F401,F403
from t_mercs_areas_lib import LEAVE, clocks  # noqa: E402
ORBS = """local s = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
local out = {} for _, o in ipairs(coop8_elements(s:call('findComponents(System.Type)', sdk.typeof('%s'))) or {}) do local p = o:call('get_GameObject'):call('get_Transform'):call('get_Position')
  out[#out + 1] = { o = o, x = p.x, y = p.y, z = p.z } end table.sort(out, function(a, b) return a.x * 1000 + a.z < b.x * 1000 + b.z end) """
TIME, ABIL = "app.TimeAdditionItem", "app.MercenariesAbilityItemController"


def orbs(c, t):
    return lua(c, ORBS % t + "local r = '' for _, e in ipairs(out) do r = r .. string.format('%.1f,%.1f,%.1f:%s:%s ', e.x, e.y, e.z, tostring(e.o:call('get_isInteracted')), tostring(e.o:call('get_isFinish'))) end return r")


def hit(c, t, i):
    return lua(c, ORBS % t + f"local e = out[{i}] if not e then return 'none' end return tostring(pcall(e.o.call, e.o, 'onInteract'))")


if "start" in sys.argv:
    start_together(0)
for c in "AB":
    lua(c, ms.PRE); lua(c, snip("keep_unpaused.lua")); loads_on(c); lua(c, "return B.god_on()")
b, a = S("B"), S("A")
if a.flow == 1 and "restart" in sys.argv:
    R = "local c = coop8_mercs_mgr('MercenariesStageController') return tostring(pcall(c.call, c, 'onRestertStage', true, sdk.find_type_definition('app.MercenariesSavePattern'):get_field('Normal'):get_data(nil)))"
    lua("B", R); b, a = until("BA", lambda s: s.flow == 17 and s.floor == 0 and s.play and s.run != b.run, 30)
if a.flow == b.flow == 17:
    lua("A", LEAVE); lua("B", LEAVE)
b, a = until("BA", lambda s: s.flow == 1 and s.play, 20)
if not check("both in an area", a.flow == b.flow == 1 and a.floor == b.floor, (b, a)): sys.exit(1)
time.sleep(4)
ta, tb = orbs("A", TIME), orbs("B", TIME)
print("   time orbs", ta); print("   ability orbs", orbs("A", ABIL))
check("the same time orbs in both", ta == tb != "", (tb, ta))
def gains(c, act, wait=4):
    """seconds each game got while act() and wait"""
    t0 = time.time(); a0, b0 = S("A").left, S("B").left
    act(); time.sleep(wait)
    a1, b1, dt = S("A").left, S("B").left, time.time() - t0
    return a1 - a0 + dt, b1 - b0 + dt


def go_to(c, i):
    r = lua(c, ORBS % TIME + f"local e = out[{i}] return tostring(B.warp(e.x + 1.2, e.y + 0.2, e.z))"); time.sleep(2)
    return r


# a time orb hit by the guest, the host far away
go_to("A", 1)
ga, gb = gains("A", lambda: hit("A", TIME, 1))
check("a time orb's seconds count in both games", ga > 25 and gb > 25 and abs(ga - gb) < 1.0, f"guest {ga:+.1f} s, host {gb:+.1f} s")
print("   ", orbs("A", TIME), "|", orbs("B", TIME))
ga, gb = gains("B", lambda: go_to("B", 1))
check("once: also when the host gets there later", abs(gb) < 1.0 and abs(ga) < 1.0, f"guest {ga:+.1f} s, host {gb:+.1f} s")
# both hit the same one, side by side
go_to("A", 2); go_to("B", 2)
GAP = next((float(x[4:]) for x in sys.argv if x.startswith("gap=")), .7)      # (.7: the friend's hit came first and the orb is just breaking: +30 s twice, 2026-12-23)
ga, gb = gains("A", lambda: (hit("A", TIME, 2), time.sleep(GAP), hit("B", TIME, 2)))
check("both hit the same one: it counts once each", 25 < ga < 35 and 25 < gb < 35, f"guest {ga:+.1f} s, host {gb:+.1f} s")
time.sleep(3); d = clocks()
check("one clock", abs(d) < 0.35, f"{d:+.2f} s")
# ability orbs: each their own
n0 = orbs("B", ABIL)
if n0:
    hit("A", ABIL, 1); time.sleep(3)
    check("an ability orb the guest takes stays for the host", orbs("B", ABIL) == n0 and ":true" in orbs("A", ABIL) or len(orbs("A", ABIL)) < len(n0), (orbs("B", ABIL), orbs("A", ABIL)))
end("TMT")
