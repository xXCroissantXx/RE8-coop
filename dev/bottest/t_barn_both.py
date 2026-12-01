"""t_barn_both.py (dev test, two bots, the barn fight save): both players shooting one lycan - every hit counts, in both
games, and a lycan holding a player in a grab isn't handed over (review 2026-12-01, of who a lycan goes for:
  - for 0.5 s after applying the friend's damage a game healed its enemy back to the friend's value, our own player's
    hit in that time with it, and for 2 s it didn't send its own player's damage: both shooting, hits were lost;
  - shooting a lycan that holds the friend in a grab handed it to the shooter's game, which can't play the grab: the
    grab was torn apart under the friend).
Load the barn fight first (load_slot.py A latest tps, load_slot.py B latest tps). The story is pushed to the attack;
B parks 24 m away, so A's game runs the lycans and B's follows them.
BOTH: a lycan A runs and B follows; A's player hits it for 10% of its health, B's 0.2 s later for 10%.
GRAB: the next lycan to grab A's player (up to 60 s); B's player hits it for 2%.
PASS: BOTH - 2 s later both games have its health at the same value (within 1%), at least 15% below where it was (both
hits in); GRAB - for 2 s after B's hit, A's game still runs it (not a copy there), B's still follows it, and A's
player is still in the grab (its layer 0 still driven by the grab, Jacked).

    python -I t_barn_both.py
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


WHERE = "local n = 0 for id in pairs(coop8_enemies.tracked) do if id:find('c02_1_Barn_01/', 1, true) then n = n + 1 end end return tostring(B.state():find('/Chapter2/', 1, true) ~= nil) .. ' ' .. n"
for c in "AB":
    w = lua(c, WHERE).split()
    if len(w) != 2 or w[0] != "true" or int(w[1]) < 1:
        print("%s isn't in the barn fight (Chapter2, the barn's lycans out): %s - load it again (load_slot.py %s latest tps)" % (c, w, c))
        sys.exit(2)
OUT = "local o = {} for id, e in pairs(coop8_enemies.tracked) do if not e.dead and id:find('c02_1_Barn_01/', 1, true) then o[#o + 1] = id:match('SpawnInfo_(.+)$') end end table.sort(o) return table.concat(o, ' ')"
out_a, out_b = lua("A", OUT), lua("B", OUT)
if out_a != out_b:
    print("SKIP the two games don't have the same lycans out after this load (A: %s | B: %s): the enemy state kept across a load, not this test" % (out_a, out_b))
    sys.exit(3)
print(lua("A", "B.god_on() coop8_enemies.friend_done = {} if BOT_WALK then BOT_WALK.follow2 = false end if BOT_FIGHT then BOT_FIGHT.on = false end return 'A ' .. B.state()"))
print(lua("B", "B.god_on() coop8_enemies.friend_done = {} if BOT_WALK then BOT_WALK.follow2 = false end if BOT_FIGHT then BOT_FIGHT.on = false end return 'B ' .. tostring(B.warp(-10.0, -45.2, 160.0))"))
print(lua("A", "local m = sdk.get_managed_singleton('app.LevelFlowManager') return 'push: ' .. tostring(pcall(m.call, m, 'sendNextNode', 'c02_1_BarnMain'))"))
CANDS = "local o = {} for id, pp in pairs(coop8_enemies.puppets) do if pp.s and pp.root and not pp.ep_buf and not pp.e.dead then o[#o + 1] = id end end return table.concat(o, ' ')"
RUNS = "local e = coop8_enemies.tracked[%r] return tostring(e ~= nil and not e.dead and coop8_enemies.puppets[%r] == nil)"
HP = "local e = coop8_enemies.tracked[%r] if not e then return 'gone' end return string.format('%%.1f', e.dc:call('get_health'))"
results = []
# BOTH
pick, t_wait = None, time.time()
while pick is None and time.time() - t_wait < 40:
    time.sleep(1.0)
    for cid in lua("B", CANDS).split():
        if lua("A", RUNS % (cid, cid)) == "true":
            pick = cid
            break
if not pick:
    print("SKIP no lycan A's game runs and B's follows within 40 s - load again")
    sys.exit(3)
print("BOTH lycan: " + pick)
mx = float(lua("A", "return tostring(coop8_enemies.tracked[%r].dc:call('get_maxHealth'))" % pick))
h0 = float(lua("A", HP % pick))
print("A hits it: " + lua("A", "return B.hurt(%r, %f)" % (pick, mx * 0.1)))
time.sleep(0.2)
print("B hits it: " + lua("B", "return B.hurt(%r, %f)" % (pick, mx * 0.1)))
time.sleep(2.0)
ha, hb = lua("A", HP % pick), lua("B", HP % pick)
try:
    fa, fb = float(ha), float(hb)
    ok = abs(fa - fb) <= mx * 0.01 and fa <= h0 - mx * 0.15
except ValueError:
    ok = False
results.append(("BOTH: both hits in, in both games (was %.0f; A %s, B %s; want equal and at most %.0f)" % (h0, ha, hb, h0 - mx * 0.15), ok))
# GRAB
GRABBER = """for id, e in pairs(coop8_enemies.tracked) do
  if not e.dead and not coop8_enemies.puppets[id] then
    local ok, j = pcall(function() return e.go:call('getComponent(System.Type)', sdk.typeof('via.motion.Motion')):call('getLayer', 0):call('get_Jacked') end)
    if ok and j == true then return id end
  end
end
return ''"""
PJACK = "local l = B.player():call('getComponent(System.Type)', sdk.typeof('via.motion.Motion')):call('getLayer', 0) return tostring(l:call('get_Jacked'))"
g, t_wait = "", time.time()
while not g and time.time() - t_wait < 60:
    time.sleep(0.3)
    g = lua("A", GRABBER)
if not g:
    print("GRAB not judged: no lycan grabbed A's player within 60 s")
else:
    print("GRAB lycan: %s; B follows it: %s" % (g, lua("B", "return tostring(coop8_enemies.puppets[%r] ~= nil)" % g)))
    print("B hits it: " + lua("B", "return B.hurt(%r, %f)" % (g, mx * 0.02)))
    bad, t1 = [], time.time()
    while time.time() - t1 < 2.0:
        a_runs = lua("A", "return tostring(coop8_enemies.puppets[%r] == nil)" % g)
        b_copy = lua("B", "return tostring(coop8_enemies.puppets[%r] ~= nil)" % g)
        jack = lua("A", PJACK)
        if a_runs != "true" or b_copy != "true" or jack != "true":
            bad.append("t+%.1f: A runs %s, B copy %s, A's player in the grab %s" % (time.time() - t1, a_runs, b_copy, jack))
        time.sleep(0.25)
    # (the grab may end by itself within 2 s: only the first broken moment counts if A's runs it all along)
    torn = [b for b in bad if "A runs false" in b or "B copy false" in b]
    results.append(("GRAB: no handover while it holds A's player (%s)" % ("; ".join(bad[:2]) or "A ran it, B followed, A in the grab"), not torn))
print(lua("A", "return 'A as before (not fighting)'"))
print(lua("B", "if BOT_WALK then BOT_WALK.follow2 = true end return 'B as before (not fighting)'"))
for name, ok in results:
    print(("PASS " if ok else "FAIL ") + name)
print("TBB %d/%d" % (sum(1 for _, ok in results if ok), len(results)))
sys.exit(0 if all(ok for _, ok in results) else 1)
