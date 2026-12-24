"""t_eveline.py (two bots, fresh.sh first): Rose's last boss (em1900) to the very end: 1 health, the last attack, the player's answer.
    python -I -X utf8 -u t_eveline.py [look|miss] [A|B]
look: only to the last attack; miss: nobody answers it; A / B: whose hit starts her finale (that player has to answer: first the big pillar, then,
once she is down, Rose's power held on her; snip/_eveline_press.lua). Then her end plays in both and the story goes on to Chapter10_5."""
import os, sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from t_boss import *  # noqa: F401,F403
from hwlib import snip
ID = "c10_4_EnemySet_01/em1900_SpawnInfo"
def ev(c, do=None): return lua(c, (f"EV_DO='{do}' " if do else "") + snip("_eveline.lua"))
def busy(): return any(lua(c, "return tostring(coop8_event_running(os.clock()) == true)") == "true" for c in "AB")
if __name__ == "__main__":
    before = saves()
    import ch10_pair
    if not check("both games in Chapter10_4", ch10_pair.pair("Chapter10_4")): raise SystemExit(1)
    for c in "AB": lua(c, open("story_lib.lua", encoding="utf-8").read()); lua(c, "return B.god_on()")
    t, last, hit, sent, done_it, nodes, off, both_t, done_t = time.time(), {}, 0, 0, None, None, None, 0, 0
    whose, held = next((a for a in sys.argv[1:] if a in ("A", "B")), None), 0
    while time.time() - t < 420 and not (done_it and time.time() - done_t > 90):
        for c in "AB":
            now = ev(c); key = "".join(ch for ch in now if not ch.isdigit())
            if key != last.get(c): print(f"{time.time() - t:5.0f} {c} {now}", flush=True); last[c] = key
        if any("FinalAttack" in x for x in last.values()) and "look" in sys.argv: break
        if "miss" in sys.argv and any("FinalAttackCharge" in x for x in last.values()) and not busy() and "boss flow 400" in ev("A"):
            for c in "AB": lua(c, "B.god_off() coop8_revive_off=nil return 1")
            OVER = "return tostring(B.game_over())..' down '..tostring(coop8_revive.downed)"
            t1, seen, over = time.time(), None, []
            while time.time() - t1 < 45 and len(over) < 2:
                st = [lua(c, OVER) for c in "AB"]; over = [x for x in st if x.startswith("true")]
                if st != seen: print(f"{time.time() - t:5.0f} over {st}", flush=True); seen = st
                time.sleep(0.5)
            check("missed: game over in both, so both start again together", len(over) == 2, st)
            for c in "AB": lua(c, "return B.god_on()")
            break
        fin = any("FinalAttack" in x for x in last.values()) and not busy()
        two = fin and all(" runs " in " " + x for x in last.values())
        off = (off or time.time()) if two else None
        both_t = max(both_t, time.time() - off) if off else both_t
        for c in "AB":           # her last attack is coming: whose finale it is answers it (Rose's power), or not
            if not done_it and "FinalAttackCharge" in last.get(c, "") and "runs" in last[c] and "boss flow 400" in ev(c) and "miss" not in sys.argv:
                time.sleep(3); lua(c, "EV_GO=8 " + snip("_eveline_press.lua")); done_it, done_t = c, time.time(); print(f"{time.time() - t:5.0f} {c} answers", flush=True)
        if done_it and "me=Finish " in last.get(done_it, "") and time.time() - held > 15:
            lua(done_it, "EV_GO=12 " + snip("_eveline_press.lua")); held = time.time(); print(f"{held - t:5.0f} {done_it} holds her power on her", flush=True)
        node = [lua(c, "return tostring((coop8_story_flows() or {})['c10_4_Main'])") for c in "AB"]
        if node != nodes: print(f"{time.time() - t:5.0f} main {node}", flush=True); nodes = node
        if done_it and any(x.startswith(("true")) for x in [lua(c, "return tostring(B.game_over())") for c in "AB"]): print("game over"); break
        if done_it and node[0] == node[1] and node[0] != "100": check("answered: the story goes on in both", True, node); break
        if busy() and time.time() - sent > 6: lua("B", "return tostring(coop8_skip_scene('bot'))"); sent = time.time()
        elif time.time() - hit > 3:
            low = whose and any(0 < float(m.group(1)) < 2500 for m in (re.search(r"hp=([0-9.]+)", x) for x in last.values()) if m)
            for c in (whose if low else "AB"): lua(c, "local n for id,e in pairs(coop8_enemies.tracked) do if id:find('em1900') and e.dc:call('get_health')>1.5 then coop8_enemies_hurt(e,B.player(),600) n=true end end return tostring(n)")
            hit = time.time()
        if all("em1900" not in lua(c, "local o='' for id in pairs(coop8_enemies.tracked) do o=o..id end return o") for c in "AB") and time.time() - t > 60: print("she is gone in both"); break
        time.sleep(0.4)
    if done_it: print("her script saw:", lua(done_it, snip("_eveline_press.lua")))
    print("end", time.time() - t); [print(c, ev(c)) for c in "AB"]
    if "look" not in sys.argv and "miss" not in sys.argv: check("her finale was answered and the story went on", done_it is not None and nodes is not None and nodes[0] != "100" and nodes[0] == nodes[1], (done_it, nodes))
    if done_it and nodes and nodes[0] != "100":
        NEXT, t2, there = "local s='' for k in pairs(coop8_story_flows() or {}) do if k:find('c10_5') then s=k end end return s", time.time(), []
        while time.time() - t2 < 150 and len(there) < 2:
            lua("B", "return tostring(coop8_skip_scene('bot'))"); time.sleep(5); there = [x for x in (lua(c, NEXT) for c in "AB") if "c10_5" in x]
        check("both go on into Chapter10_5", len(there) == 2, f"{there} after {time.time() - t2:.0f} s")
    check("run by one game in her finale (after 3 s)", both_t < 3, "%.1f s" % both_t)
    check("both games run", alive_now()); check("saves unchanged", saves() == before)
    sys.exit(done("EVELINE"))
