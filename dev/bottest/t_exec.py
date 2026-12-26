"""t_exec.py (two bots, fresh.sh first): the Executioner (em1600, Rose's castle): hurt only at his cores (front, back, leg), each with its own
health. A's shots on one and B's on another must count in both games.    python -I -X utf8 t_exec.py [step to reach, 1120]   RESUME=1: as they stand
TOUGH=1: with "Much tougher" enemies: every shot does half in both games (2 players)"""
import os, re, sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from t_boss import *  # noqa: F401,F403
from hwlib import snip
FLOW, TO = "c10_1_Main", int(sys.argv[1]) if len(sys.argv) > 1 else 1120
def step(c): return int(re.sub(r"\D", "", lua(c, f"return tostring(coop8_story_flows()['{FLOW}'])")) or 0)
def look(c, do="nil"): lua(c, f"EX_HIT={do} return 1"); return lua(c, snip("_exec.lua"))
WHICH = "em1600_SpawnInfo_0" + ("0" if TO < 1300 else "1")
def there(c): return WHICH in look(c)
if __name__ == "__main__":
    before = saves()
    import ch10_pair
    if not check("both games in Chapter10_1", bool(os.environ.get("RESUME")) or ch10_pair.pair("Chapter10_1")): raise SystemExit(1)
    for c in "AB": lua(c, open("story_lib.lua", encoding="utf-8").read()); lua(c, "return B.god_on()")
    t, hold = time.time(), 0
    while time.time() - t < 420 and not (step("B") >= TO and there("A") and there("B")):
        if any(lua(c, "return tostring(coop8_event_running(os.clock()) == true or coop8_in_play() ~= true)") == "true" for c in "AB"): lua("B", "return tostring(coop8_skip_scene('bot'))")
        elif time.time() - hold > (3 if step("B") < TO else 25): lua("B", f'return SR.send_next("{FLOW}")'); hold = time.time()
        time.sleep(2)
    print(f"{time.time() - t:.0f} s, story A {step('A')} B {step('B')}")
    for c in "AB": print("==", c, "\n", look(c), flush=True)
    check("he is out in both games", there("A") and there("B"))
    def cores(c): return [(float(m[1]), m[2] == "true", m[3] == "true") for m in re.finditer(r"health=([\d.]+)/\d+ .*?<isOpen>=(\w+) <isDead>=(\w+)", look(c))]
    runs = "A" if "copy=false" in look("A") else "B"; copy = "BA"["AB".index(runs)]
    print("run by", runs)
    DO = "for id,e in pairs(coop8_enemies.tracked) do if id:find('em1600') then local k=e.up:call('get_characterCore'):get_field('CoreList'):call('get_Item',%d) return tostring(k:call('%s')) end end"
    lua(runs, DO % (0, "requestPermitOpenCore")); lua(runs, DO % (0, "openCore")); time.sleep(2.5)
    check("a core open there is open for the friend", cores(copy)[0][1], [cores(c)[0] for c in "AB"])
    lua(runs, DO % (0, "closeCore")); time.sleep(2.5)
    check("and closed again", not cores(copy)[0][1], [cores(c)[0] for c in "AB"])
    F = 0.5 if os.environ.get("TOUGH") else 1.0
    if F != 1:
        for c in "AB": lua(c, "coop8_tough_set('much') return 1")
        time.sleep(3); check("half damage in both games", all(lua(c, "return tostring(coop8_tough.give)") == "0.5" for c in "AB"))
    was = {c: [q[0] for q in cores(c)] for c in "AB"}
    look("A", "{0,200}"); time.sleep(1.5); look("B", "{1,300}"); time.sleep(1.5)
    now = {c: [q[0] for q in cores(c)] for c in "AB"}; low = [min(was[c][i] for c in "AB") for i in range(3)]
    check("each one's shot counts in both", all(abs(now[c][0] - (low[0] - 200 * F)) < 1 and abs(now[c][1] - (low[1] - 300 * F)) < 1 for c in "AB"), (was, now))
    for i in range(3):                  # (both at the same moment, on the same core)
        for c in "AB": lua(c, "EX_HIT={0,100} return 1")
        for c in "AB": lua(c, snip("_exec.lua"))
    time.sleep(2); then = {c: cores(c)[0][0] for c in "AB"}
    check("six shots at once: each counts once", all(abs(then[c] - (now[c][0] - 600 * F)) < 1 for c in "AB"), (now, then))
    for n, who in ((1, copy), (0, runs), (2, copy)):         # (shot by shot, as a player does: the last one breaks it)
        for c in "AB": print("  ", c, cores(c))
        for _ in range(int(1 / F)): look(who, "{%d,5000}" % n); time.sleep(1.5)
        look(who, "{%d,50}" % n); time.sleep(3)
        check(f"{'the friend' if who == copy else 'who runs him'} breaks core {n}: broken in both", all(cores(c)[n][2] for c in "AB"), [cores(c)[n] for c in "AB"])
    for c in "AB": lua(c, "coop8_tough_set('normal') return 1")
    t, last = time.time(), None
    while time.time() - t < 40:
        now = (step("A"), step("B"), [lua(c, "return tostring(coop8_last_event and coop8_last_event() or coop8_event_running(os.clock()))") for c in "AB"])
        if now != last: print(f"   +{time.time() - t:.0f} s story A {now[0]} B {now[1]} scene {now[2]}", flush=True); last = now
        time.sleep(0.5)
    check("the story stands at the same step in both", step("A") == step("B"), (step("A"), step("B"))); print(look("A"), "\n", look("B"))
    check("both games run", alive_now()); check("saves unchanged", saves() == before)
    sys.exit(done("EXEC"))
