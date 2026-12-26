"""t_held_hit.py (dev probe, two bots at slot 3): does a hit on our player land while a lycan holds them? Hits of 40 on A with lycans
around it, enemy strength normal, and for each whether A was held (its layer 0 jacked).   python -I -X utf8 t_held_hit.py"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import v8bots, lycans  # noqa: E402
def lua(c, s, t=15): return str(v8bots.lua(c, s, t)[1]).strip()
HIT = """BOT_GOD_ON = false local dc = B.damage_controller() local mx = dc:call('get_maxHealth') dc:call('setHealth(System.Single, System.Single)', mx, mx)
local function held() local mo = B.player():call('getComponent(System.Type)', sdk.typeof('via.motion.Motion')) return tostring(mo:call('getLayer', 0):call('get_Jacked')) end
local e for _, x in pairs(coop8_enemies.tracked) do e = e or x.go end HELD = held
dc:call('addManualDamage(via.GameObject, System.Single)', e or B.player(), 40.0) return held() .. ' ' .. mx"""
print("lycans", len(lycans.up(lua, 3)))
tab = {}
for _ in range(40):
    held, mx = lua("A", HIT).split()[-2:]
    time.sleep(.3)
    hp, after = lua("A", "return tostring(B.damage_controller():call('get_health')) .. ' ' .. HELD()").split()
    k = held if held == after else "changing"
    tab.setdefault(k, []).append(round(float(mx) - float(hp)))
    time.sleep(.3)
lua("A", "BOT_GOD_ON = true return 1")
for k, v in tab.items(): print("held=" + k, "hits", len(v), "nothing taken", sum(x < 1 for x in v), v)
