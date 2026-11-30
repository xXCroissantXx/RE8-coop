"""run_tests.py (dev only): run the snip/t_*.lua tests in a RUNNING bot copy and print one line each.

    python -I run_tests.py B                 (every test below, in order)
    python -I run_tests.py B t_door_push ... (just these)

A test returns its PASS / FAIL line at once, or "running ..." and puts it in <GLOBAL>.result a few seconds later
(read here). Some need a place (WARP: the bot is moved there first) or another bot in the game (the friend's body).
Bot B's usual setup: first person, save slot 3 (load_slot.py B 3), bot A connected (in third person for the body's
parts: tps_continue.py A 3).
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402

SPAWN = (26.75, -34.33, 91.6)            # slot 3: the house the save starts in (doors around)
# name, result global (None: answers at once), longest wait (s), place (None: where the bot is)
TESTS = [
    ("t_fp_guard", None, 0, None), ("t_crouch", None, 0, None), ("t_edone_event", None, 0, None),
    ("t_pending_done", None, 0, None), ("t_jack_match", None, 0, None), ("t_scene_hide", None, 0, None),
    ("t_scene_rule", None, 0, None), ("t_chapter_wait", None, 0, None), ("t_chapter_back", None, 0, None),
    ("t_enemy_handover", None, 0, None), ("t_ghost_parts_fmt", None, 0, None), ("t_join_allows", None, 0, None),
    ("t_puppet_anim", "TPA", 10, None), ("t_puppet_layers", "TPL", 10, None), ("t_gun_cache", "TGC", 12, None),
    ("t_fp_live", None, 0, SPAWN), ("t_crouch_live", None, 0, None), ("t_ghost_parts", None, 0, None),
    ("t_long_action", "TLA2", 14, None), ("t_blink", "TBL", 14, None),
    ("t_door_near", "TDN", 10, SPAWN), ("t_door_noecho", "TNE", 12, None), ("t_door_openzero", "TDO2", 10, None),
    ("t_door_push", "TDP2", 12, None), ("t_lockin", "TLI", 8, None),
    ("t_gimmick_pe", "TGP", 22, (4.0, -34.6, 85.0)), ("t_pe_noback", "TNB", 6, None),
    ("t_plank_break", "TPB", 8, (108.5, -2.0, -44.5)),
    ("t_no_chapter_jump", "TNJ", 26, SPAWN),
    # review fixes 2026-11-29 (instant)
    ("t_scene_other", None, 0, None), ("t_join_hostchapter", None, 0, None), ("t_goals_follow", None, 0, None),
    ("t_eresync_validate", None, 0, None), ("t_slot_resync_memory", None, 0, None), ("t_menu_not_play", None, 0, None),
    # sessions and menus (v0.4, instant)
    ("t_forcerole", None, 0, None), ("t_f9_session", None, 0, None), ("t_quick_join", "TQJ", 8, None), ("t_cursor_keep", None, 0, None),
]


def run(c, name, glob, wait, place):
    if place:
        v8bots.lua(c, "return tostring(B.warp(%f, %f, %f))" % place, 10)
        time.sleep(5)
    ok, r = v8bots.lua(c, open(os.path.join(HERE, "snip", name + ".lua"), encoding="utf-8").read(), 30)
    r = str(r)
    if not ok:
        return "ERROR " + r
    if r.startswith("PASS") or r.startswith("FAIL") or r.startswith("SKIP") or not glob:
        return r
    end = time.time() + wait + 10
    while time.time() < end:
        time.sleep(1)
        ok, res = v8bots.lua(c, "return tostring(%s and %s.result)" % (glob, glob), 10)
        if ok and str(res) not in ("nil", "false"):
            return str(res)
    return "TIMEOUT (" + r + ")"


def main(argv):
    c = argv[1]
    want = argv[2:]
    rows = []
    for name, glob, wait, place in TESTS:
        if want and name not in want:
            continue
        res = run(c, name, glob, wait, place)
        rows.append((name, res))
        print(f"{name}: {res[:300]}", flush=True)
    passed = sum(1 for _, r in rows if r.startswith("PASS"))
    print(f"== {passed}/{len(rows)} PASS")
    return 0 if passed == len(rows) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
