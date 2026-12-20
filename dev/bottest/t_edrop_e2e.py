"""t_edrop_e2e.py (dev test, two bots in play, linked, both in slot 3; owner 2026-12-19: drops match in both games, each
picks up their own copy). Ordinary lycans brought out in both games and killed (in the host's game, then the guest's):
the guest's game drops what the host's dropped, item and count, at its own enemy's spot.
    python -I t_edrop_e2e.py"""
import re, sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from t_boss import *  # noqa: F401,F403

LOG = {"A": "C:/RE8-coop-test2/re2_framework_log.txt", "B": "C:/RE8-coop-test/re2_framework_log.txt"}
def log_len(c): return len(open(LOG[c], encoding="utf-8", errors="replace").read())
def log_new(c, n0): return open(LOG[c], encoding="utf-8", errors="replace").read()[n0:]
ASLEEP = """local o = {} for id, l in pairs(coop8_enemies.live or {}) do if id:find('em1240', 1, true) and coop8_enemies.appear_of(l.info) ~= 'Inspire' then
 if l.info:call('get_isSpawned') ~= true and l.info:call('get_isCompleted') ~= true then o[#o + 1] = id end end end table.sort(o) return table.concat(o, ' ')"""
PICK = open(dirname(abspath(__file__)) + "/snip/_pickups.lua", encoding="utf-8").read()
host = "B" if lua("B", "return tostring(coop8_enemies_is_host())") == "true" else "A"
guest = "A" if host == "B" else "B"
print("host", host, "guest", guest)
before = saves()
for c in "AB":
    lua(c, QUIET)
    lua(c, "POOLS = '^em1240Pool$' " + snip("pool_on.lua"))
ids = [i for i in lua("A", ASLEEP).split() if i in lua("B", ASLEEP).split()]
done_n = 0
for i in ids[:14]:
    if done_n >= 2:
        break
    lua(host, f"return tostring(pcall(function() coop8_enemies.live['{i}'].info:call('requestSpawn', sdk.find_type_definition('app.Spawn.SpawnStateName'):get_field('Spawn'):get_data(nil), nil) end))")
    out = False
    for _ in range(14):
        time.sleep(1); a, b = both(i)
        if a.get("out") and b.get("out") and (a.get("hp") or 0) > 1 and (b.get("hp") or 0) > 1:
            out = True; break
    if not out:
        print("  didn't come out:", i.split("/")[-1]); continue
    time.sleep(4)
    killer = host if done_n == 0 else guest
    n0 = {c: log_len(c) for c in "AB"}
    lua(killer, f"return B.hurt('{i}', 99999)")
    time.sleep(9)
    hl, gl = log_new(host, n0[host]), log_new(guest, n0[guest])
    m1 = re.search(r"enemy's drop here: (.+?) x(\d+) at (\S+) (\S+) (\S+), told", hl)
    m2 = re.search(r"enemy's drop: the host's (.+?) x(\d+), here too at (\S+) (\S+) (\S+)", gl)
    m3 = re.search(r"enemy's drop: (no word|the host's .* isn't in)", gl)
    name = i.split("/")[-1]
    if not m1:
        print(f"  {name}: no drop in the host's game (a lycan needn't drop)"); done_n += 1; continue
    check(f"{name} (killed in {killer}): the guest dropped the host's item", m2 is not None and m2.group(1) == m1.group(1) and m2.group(2) == m1.group(2),
          (m1.groups()[:2], m2 and m2.groups()[:2], m3 and m3.group(0)))
    if m2:
        hx, hy, hz = m1.group(3), m1.group(4), m1.group(5)
        gx, gy, gz = m2.group(3), m2.group(4), m2.group(5)
        ph = lua(host, f"PK_AT = {{{{{hx},{hy},{hz}}}}} " + PICK)
        pg = lua(guest, f"PK_AT = {{{{{gx},{gy},{gz}}}}} " + PICK)
        idh = re.findall(r"id=(\d+) n=(\d+)", ph); idg = re.findall(r"id=(\d+) n=(\d+)", pg)
        check(f"{name}: the same pickup lies in both games", bool(set(idh) & set(idg)), (idh, idg))
    done_n += 1
check("some were killed", done_n >= 2, done_n)
check("saves unchanged", saves() == before)
sys.exit(done("TEDROP"))
