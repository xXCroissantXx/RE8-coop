"""t_mercs_own.py (dev test, 2026-12-22): in an area of The Mercenaries, what is shared (doors, crates, a kill's score) and what is
each player's own (money). Both copies in one run: python -I t_mercs_own.py"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from t_mercs_end_lib import *  # noqa: E402,F401,F403
INV = "local i = sdk.get_managed_singleton('app.InventoryManager'):call('get_activeInventory') "
money = lambda c: int(float(lua(c, INV + "return tostring(i:call('getMoney'))")))
CRATES = """local s = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene') local r = {}
for _, c in ipairs(coop8_elements(s:call('findComponents(System.Type)', sdk.typeof('app.PropsBreakItemBoxParam'))) or {}) do local g = c:call('get_GameObject')
  local p = g:call('get_Transform'):call('get_Position') local ok, n = pcall(function() return g:call('getComponent(System.Type)', sdk.typeof('via.behaviortree.BehaviorTree')):call('getCurrentNodeName', 0) end)
  r[#r + 1] = string.format('%s@%.1f,%.1f,%.1f=%s', g:call('get_Name'):gsub('%s', '_'), p.x, p.y, p.z, tostring(ok and n)) end table.sort(r) return table.concat(r, ' ')"""
DOORS = "local r = {} for id, d in pairs(coop8_world.doors) do r[#r + 1] = id .. '=' .. tostring(d.c:get_field('DoorState')) end table.sort(r) return table.concat(r, ' ')"
table = lambda c, code: dict(x.rsplit("=", 1) for x in lua(c, code).split())
if S("B").flow == 1 and "keep" not in sys.argv:
    b4 = S("B").run
    lua("B", "local c = coop8_mercs_mgr('MercenariesStageController') c:call('onRestertStage', true, sdk.find_type_definition('app.MercenariesSavePattern'):get_field('Normal'):get_data(nil)) return 1")
    until("BA", lambda s: s.flow == 17 and s.floor == 0 and s.play and s.run != b4, 30); time.sleep(1.5)
m0 = money("A"), money("B")
lua("B", INV + f"i:call('setMoney', {m0[1] + 4321}) return 1"); time.sleep(3)
check("one player's money stays theirs", (money("A"), money("B")) == (m0[0], m0[1] + 4321), (m0, money("A"), money("B")))
fight("own")
time.sleep(2); da, db = table("A", DOORS), table("B", DOORS)
check("the same doors in both", set(da) == set(db) and len(da) > 0, (len(da), len(db), sorted(set(da) ^ set(db))[:4]))
shut = [i for i in da if da[i] == db.get(i) == "474011919" and i.startswith("Door@")]
if shut:
    d = shut[0]; x, y, z = map(float, d.split("@")[1].split(","))
    print("   ", d, lua("A", f"return tostring(B.warp({x + 2.0}, {y + .1}, {z}))")[:60]); time.sleep(2)
    print("   ", lua("A", f"DOOR_ID = '{d}' " + open("snip/_doorreq.lua", encoding="utf-8").read())[:120])
    r = till("B", f"return tostring(coop8_world.doors['{d}'].c:get_field('DoorState'))", lambda r: r != "474011919", 4, .15)
    check("a door the guest opens opens for the host", r != "474011919", (d, r))
ca, cb = table("A", CRATES), table("B", CRATES)
check("the same crates in both", set(ca) == set(cb), (len(ca), len(cb), sorted(set(ca) ^ set(cb))[:4]))
whole = [i for i in ca if ca[i] == cb.get(i) and "roken" not in ca[i]]
if whole:
    k = whole[0]; x, y, z = map(float, k.split("@")[1].split(","))
    for c in "AB": lua(c, f"return tostring(B.warp({x + 1.2}, {y + .2}, {z}))")
    time.sleep(3)
    print("   ", k, lua("A", f"CB = {{ at = {{ x = {x}, y = {y}, z = {z} }}, how = 'set' }} " + open("snip/crate_break.lua", encoding="utf-8").read().replace("CB = CB or {}", ""))[:160])
    time.sleep(4); ca2, cb2 = table("A", CRATES), table("B", CRATES)
    check("a crate the guest breaks breaks for the host", ca2.get(k) != ca[k] and cb2.get(k) == ca2.get(k), (k, ca2.get(k), cb2.get(k)))
end("TMO")
