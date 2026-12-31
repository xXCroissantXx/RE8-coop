"""t_boss_tour.py (dev test, two bots, linked): the host stepped through a chapter's main story (its scenes skipped the game's way), the
guest following; every boss that wakes on the way (the human and the mutated Dimitrescu, her daughters, Angie, Urias, Sturm...) is
checked once: same place, each player's hit counts in both games.
    python -I t_boss_tour.py <slot4|Chapter2_3|Chapter10_3|...> [minutes]        (RESUME=1: on from where both games stand; FULL=1: every
boss is beaten in normal hits of both, t_phases.py; PAUSED=A or B: that game counts as paused all the time, as with the bag open: does every
enemy still come out in it, and not only Miranda? snip/_pause_hold.lua)"""
import os, sys
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from t_boss import *  # noqa: F401,F403

BOSS = os.environ.get("BOSS") or r"em(1000|1040|106\d|1230|126\d|1290|130\d|1310|1320|1370|1380|1600|1800|1900)"
FULL = os.environ.get("FULL")
AWAKE = """coop8_enemies.validate(os.clock()) local o = {} for id, e in pairs(coop8_enemies.tracked) do local ok, r = pcall(function()
  local p = e.go:call('get_Transform'):call('get_Position') return e.go:call('get_DrawSelf') == true and p.y > -90 and not e.dead end)
  if ok and r then o[#o + 1] = id end end return table.concat(o, ' ')"""


def awake_bosses(c):
    return [i for i in lua(c, AWAKE).split() if re.search("/" + BOSS, i)]


def there(ch):
    """both in the chapter: the host's saved world for slot4, else each at its start (Shadows of Rose: ch10_pair.py)"""
    if ch == "slot4":
        return meet(ch)
    if ch.startswith("Chapter10"):
        import ch10_pair
        return ch10_pair.pair(ch)
    import main_pair
    return main_pair.pair(ch)


def look(i, flow=None):
    n = i.split("/")[-1]
    if FULL and flow:
        import t_phases
        b = see("B", i)
        go((b["x"], b["y"], b["z"])); time.sleep(4)
        t_phases.play_out(n, i, flow)
        return True
    a, b = both(i)
    go((b["x"], b["y"], b["z"])); time.sleep(4)
    far, runs = [], set()
    for _ in range(16):
        a, b = both(i)
        if not (a.get("out") and b.get("out")) or a["event"] or b["event"]:
            break
        far.append(((a["x"] - b["x"]) ** 2 + (a["y"] - b["y"]) ** 2 + (a["z"] - b["z"]) ** 2) ** .5)
        runs.add(("A" if not a["copy"] else "") + ("B" if not b["copy"] else "")); time.sleep(0.5)
    if len(far) < 8:
        print(f"  {n}: a scene or it left: not judged", short(a), short(b)); return False
    far.sort()
    print("  A", short(a), "\n  B", short(b))
    winshot.main(["", "A", f"results/tour_{n}_A.png"])
    check(f"{n}: same place", far[len(far) // 2] < 1.0, f"median {far[len(far) // 2]:.2f} m, worst {far[-1]:.2f} m, run by {runs}")
    for c in "AB":
        h0 = see(c, i).get("hp") or 0
        if h0 < 10:
            break
        hit(c, i, h0 * 0.1, h0); a, b = both(i)
        if not (a.get("hp") and b.get("hp")):
            print("  gone meanwhile", short(a), short(b)); break
        check(f"{n}: {c}'s hit counts in both", a["hp"] < h0 - 1 and abs(a["hp"] - b["hp"]) < 2, f"{h0:.0f} -> A {a['hp']:.0f}, B {b['hp']:.0f} of {a['max']:.0f}")
    return True


def tour(ch, minutes):
    if not check(ch + ": both games there", bool(os.environ.get("RESUME")) or (there(ch) if FULL else meet(ch))):
        return
    for c in "AB":
        lua(c, open(join(HERE, "story_lib.lua"), encoding="utf-8").read())
    held = os.environ.get("PAUSED")
    if held:
        if os.environ.get("NOFIX"): print("fix off:", lua(held, "coop8_nopause_spawn = function() return false end return 1"))   # (does the check see it at all?)
        for c in "AB":
            print(c, lua(c, f"PAUSE_HOLD = {'true' if c == held and not os.environ.get('NOHOLD') else 'false'} return 1") and lua(c, open(join(HERE, "snip", "_pause_hold.lua"), encoding="utf-8").read()))
    flow = next((f.split("=")[0] for f in state("B")["flows"].split() if f.split("=")[0] == (("c0" if not ch.startswith("Chapter10") else "c") + (ch if ch != "slot4" else "Chapter2_2")[7:] + "_Main")), None)
    seen, t, last, hold, stuck = {}, time.time(), None, time.time(), 0
    while time.time() - t < minutes * 60 and flow:
        if not alive_now():
            check(f"both games run (last step {last})", False, set(sp.copy_pids())); return
        node, na = (lua(c, f"return tostring(coop8_story_flows()['{flow}'])") for c in "BA")
        if node != last:
            print(f"{time.time() - t:4.0f} s  B {flow} {node}, A {na}", flush=True); last, hold, stuck = node, time.time(), 0
        if node == "nil":
            break
        busy = [c for c in "AB" if lua(c, "return tostring(coop8_event_running(os.clock()) == true or coop8_in_play() ~= true)") == "true"]
        if busy:
            if lua("B", "return tostring(coop8_skip_scene('bot'))") != "true" and time.time() - hold > 60:
                lua("B", f'return SR.send_next("{flow}")'); hold = time.time()
            time.sleep(1); continue
        here = set(awake_bosses("A")) & set(awake_bosses("B"))
        new = [i for i in here if seen.get(i) != "ok" and seen.get(i, 0) < 2]
        if new:
            print("  awake:", new[0], flush=True)
            seen[new[0]] = "ok" if look(new[0], flow) else seen.get(new[0], 0) + 1
            continue
        if time.time() - hold > 7:
            lua("B", f'return SR.send_next("{flow}")'); stuck += 1; hold = time.time()
            if stuck > 6:
                print("  the story doesn't go on from here"); break
        time.sleep(1)
    if held:
        time.sleep(4); say = {c: lua(c, "return PHOLD_SAY() .. '|' .. tostring(PHOLD_ERR)").split("|") for c in "AB"}
        for c in "AB": print(f"  {c}: {say[c][0]} came out: {say[c][2][:700]}  error {say[c][3]}")
        print("  paused:", lua(held, "return tostring(sdk.find_type_definition('app.PauseProxy'):get_method('get_pauseRequestBits'):call(nil)) .. ' let out ' .. tostring(coop8_nopause.spawns)"))
        for c in "AB": open(join(HERE, "results", f"phold_{c}.txt"), "w", encoding="utf-8").write(lua(c, "return table.concat(PHOLD_LOG, string.char(10))", 20))
        other = "B" if held == "A" else "A"; bare = lambda s: sorted(x.split("@")[0] for x in s.split())
        only = [x for x in bare(say[other][2]) if x not in bare(say[held][2])]
        late = {c: {x.split("@")[0]: tuple(float(v) for v in re.findall(r"(?:waited|off) ([\d.]+)", x)) for x in say[c][1].split("; ") if x} for c in "AB"}
        print(f"  late in {other}, not paused: {late[other]}\n  only out in {other}: {only}")
        worse = {n: v for n, v in late[held].items() if any(v[k] > late[other].get(n, (0, 0))[k] + 3 for k in (0, 1))}      # (some wait by themselves: their scene, the pool)
        check(f"no enemy held back in {held}, paused all the time", not worse and int(say[held][0]) > 0, worse)
    print("bosses seen:", {k.split("/")[-1]: v for k, v in seen.items()}, "last step", last)
    check("both games run", alive_now())
    check("the guest is on the host's step", lua("A", f"return tostring(coop8_story_flows()['{flow}'])") == lua("B", f"return tostring(coop8_story_flows()['{flow}'])"), last)


if __name__ == "__main__":
    before = saves()
    tour(sys.argv[1], float(sys.argv[2]) if len(sys.argv) > 2 else 9)
    check("saves unchanged", saves() == before)
    sys.exit(done("TTOUR"))
