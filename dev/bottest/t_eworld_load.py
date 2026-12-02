"""t_eworld_load.py (dev test, two bots): a game whose world restarts (a load) tells the friend's game, which forgets
what it kept of the old world's enemies. Found on the bots 2026-12-01 (bot B's log): what one game had kept of the
friend's world - its finished spawn points, its finishes, kills and spawns waiting for an enemy to come out - outlived
the friend's load, and finished or put back a lycan that was alive in the friend's new world: missing in one game only.
B sends A "edone", "ekill" and "espawn" for three made-up spawn points, as its game does for spawn points that aren't
out in A yet; A keeps them (friend_done + pending_done, pending_kill, pending_spawn). Then B loads its latest save
(load_slot.py). PASS: after B's load A has forgotten all three.

    python -I t_eworld_load.py [tps|fps]     (the view B loads in; default tps)
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
import load_slot  # noqa: E402
VIEW = sys.argv[1] if len(sys.argv) > 1 else "tps"
DONE, KILL, SPAWN = "__t_ew/em_done_SpawnInfo", "__t_ew/em_kill_SpawnInfo", "__t_ew/em_spawn_SpawnInfo"


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


KEPT = ("local E = coop8_enemies local t = {} "
        "if E.friend_done['%s'] then t[#t + 1] = 'friend_done' end if E.pending_done['%s'] then t[#t + 1] = 'pending_done' end "
        "if E.pending_kill['%s'] then t[#t + 1] = 'pending_kill' end if E.pending_spawn['%s'] then t[#t + 1] = 'pending_spawn' end "
        "return #t .. ' ' .. table.concat(t, ',')") % (DONE, DONE, KILL, SPAWN)
CLEAN = ("local E = coop8_enemies E.friend_done['%s'], E.pending_done['%s'], E.pending_kill['%s'], E.pending_spawn['%s'] = nil, nil, nil, nil "
         "return 'clean'") % (DONE, DONE, KILL, SPAWN)


def main():
    here = lua("A", "return tostring(coop8_friend_pos and coop8_friend_pos(os.clock()) ~= nil) .. ' ' .. tostring(coop8_settled and coop8_settled(os.clock()))")
    if here != "true true":
        print("SKIP A doesn't see B (friend here, settled: %s): start both and link them first" % here)
        return 2
    print("A", lua("A", CLEAN))
    print("B sends:", lua("B", "coop8_send_event('edone %s') coop8_send_event('ekill %s') coop8_send_event('espawn %s') return 'sent'" % (DONE, KILL, SPAWN)))
    kept, end = "", time.time() + 20
    while time.time() < end:
        kept = lua("A", KEPT)
        if kept.startswith("4 "):
            break
        time.sleep(1)
    print("A kept:", kept)
    if not kept.startswith("4 "):
        print("SKIP A didn't keep B's three marks (%s): the link?" % kept)
        lua("A", CLEAN)
        return 2
    t0 = time.time()
    rc = load_slot.main("B", "latest", VIEW)
    print("B loaded (rc %s) in %.0f s" % (rc, time.time() - t0))
    left, end = kept, time.time() + 30
    while time.time() < end:
        left = lua("A", KEPT)
        if left.startswith("0"):
            break
        time.sleep(2)
    lua("A", CLEAN)
    if rc != 0:
        print("SKIP B's load didn't finish (rc %s); A after it: %s" % (rc, left))
        return 2
    if not left.startswith("0"):
        print("FAIL A still keeps B's old world's marks after B's load: %s" % left)
        return 1
    print("PASS A forgot B's old world's marks when B loaded (4 of 4)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
