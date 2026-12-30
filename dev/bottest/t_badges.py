"""t_badges.py (dev test): what coop8_badges.lua writes for the launcher, in the real games. Both copies at the main menu, or in a stage.
    python -I -X utf8 t_badges.py numbers        the game's own numbers: difficulties, ranks
    python -I -X utf8 t_badges.py mercs          a stage lost together (from both main menus)
    python -I -X utf8 t_badges.py look <what>    the file of both games now, checked for an event <what> (story, rose, mercenaries)
    python -I -X utf8 t_badges.py cost           what a look costs, in ms"""
import json, os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from t_mercs_end_lib import *  # noqa: E402,F401,F403
DATA = {"A": r"C:\RE8-coop-test2\reframework\data\coop8_badges.json", "B": r"C:\RE8-coop-test\reframework\data\coop8_badges.json"}
def read(c):
    for _ in range(5):
        try: return json.load(open(DATA[c], encoding="utf-8"))
        except ValueError: time.sleep(0.2)
def last(c, what):
    ev = [e for e in (read(c).get("events") or []) if e["what"] == what]
    return ev[-1] if ev else {}
def fresh_file(c):
    f = read(c); return time.time() - f["t"] < 25 and f["mod"] != "-"
WHAT = sys.argv[1]
if WHAT == "numbers":
    N = """local o = {} for _, p in ipairs({ { 'app.GUIDifficultyType', { 'Easy', 'Normal', 'Hard', 'VeryHard' } }, { 'app.MercenariesClearRankDefinition', { 'A', 'B', 'C', 'S', 'SS', 'SSS' } } }) do
        for _, n in ipairs(p[2]) do o[#o + 1] = n .. '=' .. tostring(sdk.find_type_definition(p[1]):get_field(n .. 'Hash'):get_data(nil)) end end return table.concat(o, ' ')"""
    n = dict(x.split("=") for x in lua("A", N).split()); print(n)
    check("Village of Shadows is 3214231311", n["VeryHard"] == "3214231311")
    ours = dict(x.split("=") for x in lua("A", "local o = {} for k, v in pairs(coop8_badges_ranks) do o[#o + 1] = k .. '=' .. v end return table.concat(o, ' ')").split())
    check("the ranks' numbers are the game's", len(ours) == 6 and all(n[k] == v for k, v in ours.items()), ours)
if WHAT == "cost":
    for c in "AB":
        print(c, lua(c, """local f = function(g, n) local t = os.clock() for _ = 1, n do g() end return (os.clock() - t) * 1000 / n end
            return string.format('chapter %.2f ms, ending %.2f ms, friends %.3f ms, in play %.3f ms', f(coop8_current_chapter, 100), f(coop8_coopsave_ending, 100), f(function() coop8_friends_near(os.clock()) end, 100), f(coop8_in_play, 100))"""))
if WHAT == "mercs":
    start_together(0)
    for c in "AB": lua(c, snip("keep_unpaused.lua")); lua(c, "return B.god_on()"); loads_on(c)
    host = "B" if lua("B", "return tostring(coop8_enemies_is_host())") == "true" else "A"
    check("in an area", fight("badges")); time.sleep(20)
    f = {c: read(c) for c in "AB"}
    check("both write their file, with one friend", all(fresh_file(c) and f[c]["friends"] == 1 and f[c]["chapter"] == "Mercenaries" for c in "AB"), f)
    lua(host, "local t = coop8_mercs_mgr('TimeController') local l = t:call('get_remainTimeSec') if l > 4 then t:set_field('AdjustTimeSec', (t:get_field('AdjustTimeSec') or 0) - (l - 3)) end return 1")
    time.sleep(4); check("the stage's result", to_result()); time.sleep(14)
if WHAT in ("mercs", "look"):
    what = "mercenaries" if WHAT == "mercs" else sys.argv[2]
    for c in "AB":
        e = last(c, what); print(c, json.dumps(e), "| together", read(c).get("together"), "alone", read(c).get("alone"))
        check(f"{c}: {what} is there, one friend, one witness", e.get("friends") == 1 and e.get("seen") == 1, e)
        if what == "mercenaries": check(f"{c}: the rank and whether it was lost", "rank" in e and "game_over" in e, e)
    a, b = last("A", what), last("B", what)
    check("the same in both games", all(a.get(k) == b.get(k) for k in ("stage", "rank", "game_over", "last_chapter"))
          and (a.get("difficulty") == b.get("difficulty") or 0 in (a.get("difficulty"), b.get("difficulty"))))     # (0: a chapter a script started, nobody picked one)
    for c in "AB":
        bad = [x for x in open(LOG[c], errors="replace") if "coop8_badges] error" in x]
        check(f"no script errors in {c}", not bad, bad[:2])
print("TBADGES %d/%d" % (sum(RESULTS), len(RESULTS)))
sys.exit(0 if all(RESULTS) else 1)
