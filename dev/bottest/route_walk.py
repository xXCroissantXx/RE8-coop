"""route_walk.py: bot A plays the story forward the way the game expects; bot B must be carried along by the mod.

The chapter's route comes from the game itself (snip/route.lua): every behaviour tree that advances a story flow, the
node it belongs to and, when it is a trigger zone, where the zone is. For the flow's current node, A is teleported
into the zone and the game advances by itself; steps that wait for something else (a state, an event's end, enemies
dead, an interaction) get a few seconds to happen on their own and are then advanced with the game's own
LevelFlowManager.sendNextNode. After every step both games are snapshotted and compared (story_lib.lua).

    python -I route_walk.py [max_steps] [--only FLOW]
Writes results/route_<time>.jsonl; prints one block per step. Every A-vs-B difference is something not shared yet.
"""
import json, os, re, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from story_run import src, lua, alive, snap, diff
from story_walk import busy

import v8bots
# Copy A's data folder (snip/route.lua writes coop8_route.txt there). Until 2026-11-28 16:50 this pointed at the
# owner's game folder by mistake and read a stale route from 2026-11-27 22:11.
A_DIR = os.path.join(v8bots.COPIES["A"], "reframework", "data")
QUICK = os.environ.get("QUICK") == "1"       # shorter waits in the zones (a story whose steps are pushed anyway)
ZONE_WAIT, OWN_WAIT, SCENE_WAIT = (3, 2, 60) if QUICK else (10, 4, 150)
SCENE_WAIT = int(os.environ.get("SCENE_WAIT", SCENE_WAIT))
SKIP_SCENES = os.environ.get("SKIP") == "1"      # (scenes of Shadows of Rose skip without locking the other copy)
# Steps that wait for a scripted moment (a state set when a scene, timer or fight is over) get this long to finish
# on their own before they are pushed: pushing c02_1_Main 1450 -> 1500 six seconds into its scripted moment froze
# both games (2026-11-27 05:26, and bot B alone at the same place earlier).
SLOW_WAITS = ("FsmStateCheck", "WaitGameEventEnd", "EnemyDeadCheck", "WaitEmBattleEnd", "Wait", "EventSkipAfterCareCheck", "FSMEventTimingCheckAction")
SLOW_WAIT = 6 if QUICK else 25
NEVER_PUSH = set()
# Where a player stands in a real game as this step's scene begins: both go there first. Pushed from 25-40 m off, the place wasn't loaded and the scene
# played without it (the first house: no gun, curtain, roof or table; the owner, 2026-12-24 and 27; two_scenes.sh near / far).
STAND = {("c02_1_BarnMain", "110"): (-6.5, -44.6, 157.5)}
# Story strands the walk must never push (2026-11-28): the castle's handcuffed bedroom. Pushing it left Ethan hanging
# cuffed on a grey screen with nothing to free him; the bots can't do the struggle yet. The walk stops there.
NEVER_PUSH_FLOWS = {"c02_2_Sub_BedRoomHandCuffs"}
KILL_ALL = ("local n = 0 for id, e in pairs(coop8_enemies and coop8_enemies.tracked or {}) do if not e.dead then "
            "local ok = pcall(function() e.dc:call('addManualDamage(via.GameObject, System.Single)', B.player(), 1000000.0) end) "
            "if ok then n = n + 1 end end end return n .. ' hit'")


def patient(f, sec=90):
    """an answer, or None after sec: a lift between two areas loads for a while, and the game has no story flows then (2026-12-30)"""
    t = time.time(); v = f()
    while not v and time.time() - t < sec:
        time.sleep(2); v = f()
    return v
def flows(c):
    ok, text = lua(c, "local t=coop8_story_flows() local s={} for k,v in pairs(t) do s[#s+1]=k..'='..v end return table.concat(s,' ')", 20)
    return dict(p.split("=") for p in text.split()) if ok else None


def flow_in(name, ch):
    """Is this flow the chapter's own? Shadows of Rose: Chapter10_2_1 has c10_2_1_Main, and c10_2_Boss belongs to every 10_2_x."""
    m = re.match(r"^c10_(\d)(?:_(\d))?_", name)
    if m and (ch or "").startswith("Chapter10"):
        return ch == f"Chapter10_{m.group(1)}" + (f"_{m.group(2)}" if m.group(2) else "") or (m.group(2) is None and ch.startswith(f"Chapter10_{m.group(1)}_"))
    return flow_chapter(name) == ch


def flow_chapter(name):
    m = re.match(r"^c0?(\d+)_(\d)_", name) or re.match(r"^c0?(\d+)_", name)
    if not m:
        return None
    return "Chapter" + m.group(1) + (("_" + m.group(2)) if m.lastindex and m.lastindex >= 2 else "")


FADE_FIX = ('local fm=sdk.get_managed_singleton("app.FadeManager") if not fm then return "none" end '
            'local lbl=fm:call("getLastRequestedFadeOutLabel") '
            'if lbl and lbl~="" then return "fade in "..tostring(lbl).." "..tostring(pcall(fm.call,fm,"requestFadeIn",lbl)) end return "none"')


BOSS_OUT = ('local o={} for id,e in pairs(coop8_enemies and coop8_enemies.tracked or {}) do '
            'if (id:find("Boss") or id:find("boss")) and not e.dead then o[#o+1]=id end end return table.concat(o," ")')
if os.environ.get("WALK_BOSS"):      # (castle_fights.py: these enemies, drawn and alive; WALK_DONE: fought already)
    BOSS_OUT = ("local o,done={},' " + os.environ.get("WALK_DONE", "") + " ' for id,e in pairs(coop8_enemies and coop8_enemies.tracked or {}) do for w in ('"
                + os.environ["WALK_BOSS"] + "'):gmatch('%S+') do if id:find('/'..w,1,true) and not e.dead and not done:find(' '..id..' ',1,true) "
                "and coop8_alive(e.go) and e.go:call('get_DrawSelf') == true and e.go:call('get_Transform'):call('get_Position').y > -90 then o[#o+1]=id end end end return table.concat(o,' ')")


ENEMY_NEAR = ('local me=B.player():call("get_Transform"):call("get_Position") local o={} '
              'for id,e in pairs(coop8_enemies and coop8_enemies.tracked or {}) do if not e.dead and not id:find("Animal") then '
              'local p=e.go:call("get_Transform"):call("get_Position") local d=math.sqrt((p.x-me.x)^2+(p.z-me.z)^2) '
              'local th=e.up:call("get_think") local on=th and th:call("get_Enabled") '
              'if p.y>-90 and d<25 then o[#o+1]=id end end end return table.concat(o," ")')


def enemy_near():
    """enemies (not animals) out within 25 m of copy A's player (empty string: none)"""
    ok, t = lua("A", ENEMY_NEAR, 15)
    return t.strip() if ok else ""


def boss_out():
    """spawn points of bosses that are out and alive in copy A (empty string: none)"""
    ok, t = lua("A", BOSS_OUT, 15)
    return t.strip() if ok else ""


def chapter_rank(ch):
    m = re.match(r"^Chapter(\d+)_?(\d*)$", ch or "")
    return int(m.group(1)) * 100 + (int(m.group(2)) if m.group(2) else 0) if m else -1


def chapter(c):
    """The chapter being played: the latest chapter that has a *_Main flow loaded. (SceneTransitionManager's
    CurrentChapter isn't kept up by in-game chapter changes: it said Chapter1 in a game standing in Chapter2_7.)"""
    if os.environ.get("CH"):        # (Shadows of Rose: the game says "Chapter10_2" for each of 10_2_1 .. 10_2_5)
        return os.environ["CH"]
    # the chapter the game last went into (coop8_story's hook on every chapter change): a chapter that swaps its
    # story out mid-way (Chapter2_7 loads the village's c02_1_ flows as scenery) can't fool it (2026-11-27 18:12:
    # the walk turned to c02_1_ flows and pushed the village's story)
    ok, text = lua(c, 'return tostring(coop8_entered_chapter)', 20)
    if ok and text.strip().startswith("Chapter"):
        return text.strip()
    ok, text = lua(c, 'local o={} for k in pairs(coop8_story_flows()) do o[#o+1]=k end return table.concat(o," ")', 20)
    if ok:
        mains = [flow_chapter(n) for n in text.split() if n.endswith("_Main") and flow_chapter(n)]
        if mains:
            return max(mains, key=chapter_rank)
    ok, text = lua(c, 'local s = sdk.get_managed_singleton("app.SceneTransitionManager") return tostring(s and s:call("get_CurrentChapter"))', 20)
    return text.strip() if ok else None


def read_route():
    ok, text = lua("A", src(os.path.join("snip", "route.lua")), 90)
    route = {}
    if not ok:
        return route
    with open(os.path.join(A_DIR, "coop8_route.txt"), encoding="utf-8", errors="replace") as f:
        for line in f:
            p = line.rstrip("\n").split("\t")
            if p and p[0] == "Z" and len(p) >= 6:
                route.setdefault(("Z", p[1], p[2]), []).append({"tree": p[3], "waits": p[4], "zone": p[5]})
                continue
            if len(p) >= 7:
                route.setdefault((p[0], p[1]), []).append({"tree": p[2], "waits": p[4], "comps": p[5], "zone": p[6]})
    return route


def next_node(flow):
    ok, text = lua("A", f'return SR.next_node("{flow}")', 20)
    cur, nxt = (text.split() + ["?", "?"])[:2]
    return cur, nxt


def wait_node(flow, was, seconds):
    """Wait for `flow` to leave node `was`. A change counts once two reads in a row agree, and "gone" (the flow not
    listed) only after three missing reads in a row: at 0.25 s polls the flow list was sometimes read mid-update
    with a flow missing, and the walk took that for steps (2026-11-28, c02_1_BarnMain 200 -> gone x8)."""
    end = time.time() + seconds
    seen, count = None, 0
    while time.time() < end:
        f = flows("A")
        if f is None:
            return None
        v = f.get(flow, "gone")
        if v != was:
            count = count + 1 if v == seen else 1
            seen = v
            if count >= (3 if v == "gone" else 2):
                return v
        else:
            seen, count = None, 0
        time.sleep(0.25)
    return was


BODY = """local now = os.clock() if not coop8_event_running(now) then return "-" end local g, shown = coop8_ghost_body()
return (coop8_cutscene_running(now) and "skip" or "play") .. " " .. tostring(coop8_scene_ours(now)) .. " " .. tostring(g ~= nil and shown) .. " "
    .. tostring(coop8_running_scene_names()[1])"""
bodies = {}


def look_bodies():
    """Is the friend's body drawn in a scene here (not in its first second: the scene is still taking over)? -> bodies"""
    for c in "AB":
        w = lua(c, BODY, 6)[1].split()
        w = w[w.index("OK") + 1:] if "OK" in w else w
        if len(w) >= 4:
            k = (c, w[3].split("[")[0], w[0], w[1]); b = bodies.setdefault(k, [time.time(), 0, 0])
            if time.time() - b[0] > 1.5: b[1 if w[2] == "true" else 2] += 1


def settle():
    """Wait until no scene runs in either game. A scene that can be skipped is skipped the game's own way, asked in
    copy A only and at most every 6 s (the mod passes a skip on to the friend's game; asking both games every 2 s
    skipped twice and locked a copy's pause menu, 2026-11-27). One that can't be skipped (a state you play in) is
    left after SCENE_WAIT. No fixed pause when no scene runs (it cost 5 s a step)."""
    t0, skip_t = time.time(), -100.0
    time.sleep(0.5)
    while busy("A") or busy("B"):
        if alive() != 2:
            return "a copy is gone (crash?)"
        # No skipping in the two-copy test (2026-11-28): a skip in a copy whose window is in the background opened
        # its pause menu during the skip's fade and locked it (input forbidden "for fade"); in real play each game
        # is in front on its own PC. Scenes are waited out instead (SCENE_WAIT).
        if SKIP_SCENES and time.time() - skip_t > 6:
            skip_t = time.time()
            lua("A", "return tostring(coop8_skip_scene and coop8_skip_scene('bot'))")
        look_bodies()
        if time.time() - t0 > SCENE_WAIT:
            return "still in a scene after %d s" % SCENE_WAIT
        time.sleep(0.5)
    time.sleep(0.5)
    return None


def dead(c):
    ok, text = lua(c, "return tostring(B.game_over())", 10)
    return ok and "true" in text


def recover(last_main, deadly, step_key):
    """A bot is on the "You are dead" screen. Saves are blocked, so Restart goes back to the prologue: press it in
    both games, load in again and fast-forward the story to where the main flow was. The zone that killed is
    remembered so it isn't walked into again."""
    import subprocess
    deadly.add(step_key)
    print(f"\n!!!! a bot died at {step_key}; restarting both and fast-forwarding to {last_main}")
    # (pressing Restart only helps the game that shows the screen; the other one would stay where it is, in another
    #  chapter: 2026-11-27 10:09. Both games are started again instead.)
    r = subprocess.run([sys.executable, "-I", os.path.join(HERE, "start_pair.py")], capture_output=True, text=True, timeout=1500)
    if r.returncode != 0:
        print(r.stdout[-600:], r.stderr[-300:]); return False
    if last_main:
        r = subprocess.run([sys.executable, "-I", os.path.join(HERE, "ff.py"), last_main[0], last_main[1]], capture_output=True, text=True, timeout=1800)
        print("   " + r.stdout.strip()[-300:])
        if r.returncode != 0:
            return False
    for c in "AB":
        for f in ("bot_prelude.lua", "story_lib.lua"):
            lua(c, src(f))
        lua(c, "B.god_on() return SR.take()")
    return True


def scene_running(c):
    ok, text = lua(c, "return tostring(coop8_event_running and coop8_event_running())", 10)
    return (not ok) or "true" in text


def main(argv):
    args = [a for a in argv[1:] if not a.startswith("--")]
    only = argv[argv.index("--only") + 1] if "--only" in argv else None
    if only in args:
        args.remove(only)
    max_steps = int(args[0]) if args else 40
    stop_boss = "--stop-boss" in argv      # stop as soon as a boss is out (to test boss fights)
    stop_enemy = "--stop-enemy" in argv    # stop as soon as an enemy is out near the players (hit / grab tests)
    stop_at = None
    if "--stop-at" in argv:
        sa = argv[argv.index("--stop-at") + 1]
        if sa in args:
            args.remove(sa)
        f, n = sa.split("=")
        stop_at = (f, int(n))
    if alive() != 2:
        print("need both copies running"); return 1
    for c in "AB":
        for f in ("bot_prelude.lua", "story_lib.lua"):
            ok, text = lua(c, src(f))
            if not ok:
                print(c, f, text); return 1
        lua(c, "B.god_on() return SR.take()")
    os.makedirs(os.path.join(HERE, "results"), exist_ok=True)
    path = os.path.join(HERE, "results", time.strftime("route_%Y%m%d_%H%M%S.jsonl"))
    issues, route, route_ch, forced = [], {}, None, {}
    deadly, last_main, last_key, deaths = set(), None, None, 0
    with open(path, "w", encoding="utf-8") as out:
        for step in range(max_steps):
            if dead("A") or dead("B"):
                deaths += 1
                issues.append((str(last_key), "a bot died"))
                if deaths > 4 or not recover(last_main, deadly, last_key):
                    issues.append((str(last_key), "couldn't recover from the death")); break
                route_ch = None
                continue
            ch = chapter("A")
            if ch != route_ch:
                route, route_ch = read_route(), ch
                print(f"\n#### chapter {ch}: route has {sum(len(v) for v in route.values())} advancing trees")
                os.makedirs(os.path.join(HERE, "catalog"), exist_ok=True)
                try:
                    with open(os.path.join(A_DIR, "coop8_route.txt"), encoding="utf-8", errors="replace") as f, \
                         open(os.path.join(HERE, "catalog", f"{ch}_route.txt"), "w", encoding="utf-8") as g:
                        g.write(f.read())
                except OSError:
                    pass
            fl = patient(lambda: flows("A"))
            if not fl:
                issues.append((step, "A doesn't answer")); break
            # --stop-at FLOW=NODE: stop once that flow is at NODE or later (2026-11-28: to test at the barn siege
            # while its lycans still fight, instead of pushing past its WaitEmBattleEnd)
            if stop_at and stop_at[0] in fl and fl[stop_at[0]].isdigit() and int(fl[stop_at[0]]) >= stop_at[1]:
                print(f"\nSTOP-AT {stop_at[0]} reached {fl[stop_at[0]]}"); break
            # side flows that are under way first (they are the detail inside a main step), then the main flow
            cands = []
            for name, node in sorted(fl.items()):
                if only and name != only:
                    continue
                # only the flows of the chapter being walked (2026-11-27 17:45: Chapter2_7's node 500 loaded the
                # castle's c02_2_ trees as scenery; the walk pushed c02_2_Main and the handcuffed-bedroom flow
                # from 0 and wrecked the owner's game)
                if not flow_in(name, ch):
                    continue
                cur, nxt = next_node(name)
                if nxt in ("nil", "gone", "?"):
                    continue
                main_flow = name.endswith("_Main")
                if not main_flow and cur == "0":
                    continue            # a side flow that hasn't been started by the story yet
                # a flow that didn't move when pushed twice goes to the back (side stories the story has left behind)
                cands.append((forced.get((name, cur), 0) >= 2, main_flow, forced.get((name, cur), 0), name, cur, nxt))
            if not cands:
                print("\nno flow can advance: the chapter's flows are at their ends"); break
            cands.sort()
            _, _, _, flow, cur, nxt = cands[0]
            last_key = (flow, cur)
            for name, node in fl.items():
                if name.endswith("_Main") and node != "0":
                    last_main = (name, node)
            trees = route.get((flow, cur), [])
            # (a zone at 0 0 0 is a node without a place: a warp there, 150 m off, unloaded the barn as its last scene began - no hammer, no arrow)
            placed = lambda t: any(abs(float(v)) > 0.01 for v in t["zone"].split()[:3])
            zones = [t for t in trees if t["zone"] != "-" and "TriggerInAction" in t["comps"] and not t["waits"] and placed(t)]
            pre_a = patient(lambda: snap("A"))
            if pre_a is None:
                issues.append((f"{flow} {cur}", "A doesn't answer")); break
            t0 = time.time()
            how, now_node = None, cur
            for z in zones:
                x, y, zz = z["zone"].split()[:3]
                lua("A", f"return B.warp({x}, {y}, {zz})")
                now_node = wait_node(flow, cur, ZONE_WAIT)
                if now_node != cur:
                    how = f"zone {z['tree']} at {x} {y} {zz}"; break
            if how is None:
                # the step's other trigger zones (a zone that sets a state, starts a scene...): walk into each
                zs = [z for z in route.get(("Z", flow, cur), []) if z["zone"] != "-" and placed(z)]
                zs.sort(key=lambda z: (0 if "FsmStateSet" in z["waits"] else 1 if "GameEventSet" in z["waits"] else 2))
                for z in ([] if (flow, cur) in deadly else zs[:5]):
                    x, y, zz = z["zone"].split()[:3]
                    lua("A", f"return B.warp({x}, {y}, {zz})")
                    now_node = wait_node(flow, cur, 3 if QUICK else 14)
                    if now_node != cur:
                        how = f"zone of {z['tree']} ({z['waits']}) at {x} {y} {zz}"; break
            if how is None:
                slow = any(w in SLOW_WAITS for t in trees for w in t["waits"].split(","))
                now_node = wait_node(flow, cur, SLOW_WAIT if slow else OWN_WAIT)
                if now_node != cur:
                    how = "by itself (" + ", ".join(sorted({t["waits"] or t["tree"] for t in trees}))[:80] + ")"
            if stop_boss and boss_out():
                print(f"\n== boss out ({boss_out()}) at {flow} {cur}: stopping here")
                break
            if how is None and any(w in ("EnemyDeadCheck", "WaitEmBattleEnd") for t in trees for w in t["waits"].split(",")):
                # the step waits for enemies to die: A kills the ones that are out (B's must die through the mod)
                ok, text = lua("A", KILL_ALL, 20)
                now_node = wait_node(flow, cur, 15)
                if now_node != cur:
                    how = "A killed the enemies that were out (" + text.strip()[:60] + ")"
            # A step that waits for a whole other chapter to be finished (isCompleteCheckChapter2_3 / 2_4 in the hub
            # Chapter2_6) is never pushed: pushing c02_6_Main past them left Ethan hanging in cuffs (clip 980,
            # Die_Stand_Ceiling_Loop) with nothing to free him, 2026-11-27. The walk stops there; the chapter switcher
            # goes into that chapter instead.
            waits_chapter = [w for t in trees for w in t["waits"].split(",") if w.startswith("isCompleteCheckChapter")]
            if how is None and waits_chapter:
                print("")
                print(f"== {flow} {cur}: waits for {waits_chapter[0][len('isCompleteCheck'):]} to be finished; stopping here")
                break
            if how is None and flow in NEVER_PUSH_FLOWS:
                print("")
                print(f"== {flow} {cur}: a step the bots can't play (never pushed); stopping here")
                break
            if how is None and (flow, cur) in NEVER_PUSH:
                how = "left alone (pushing this step froze the game); waits for: " + "; ".join(sorted({(t["waits"] or t["tree"]) for t in trees}))[:120]
                forced[(flow, cur)] = forced.get((flow, cur), 0) + 3
            if how is None and (scene_running("A") or scene_running("B")):
                # never push the story on in the middle of a scene (four frozen games, 2026-11-27)
                st = settle()
                now_node = wait_node(flow, cur, 5)
                if now_node != cur:
                    how = "by itself once the scene was over"
                elif st and "--no-push-in-scene" in argv:
                    # (2026-11-28) the end-of-village scenes must play out for the castle's handcuff scene to form;
                    # pushing through a state you play in (the truck, c21e400_01) broke that chain
                    print(f"STOP {flow} {cur}: {st}; not pushing through a scene", flush=True)
                    return 0
            # (a scene still running after settle() can't be skipped: a state you play in, like carrying the baby;
            #  pushing through that one has always been fine)
            if how is None and (flow, cur) in STAND:
                for c in "AB":
                    lua(c, "return B.warp(%f, %f, %f)" % STAND[flow, cur])
                time.sleep(20)
            if how is None:
                lua("A", f'return SR.send_next("{flow}")')
                now_node = wait_node(flow, cur, 8)
                forced[(flow, cur)] = forced.get((flow, cur), 0) + 1
                how = "pushed with sendNextNode; the game waits for: " + "; ".join(sorted({(t["waits"] or t["tree"]) for t in trees}))[:160]
            stuck = settle()
            # a pushed step can leave the screen faded out (c02_7_Main 350 -> 400 "RequestFadeOut": black screen in
            # the owner's game, the fade-in step was never reached): lift the game's last fade when no scene runs
            if "RequestFadeOut" in how and not (scene_running("A") or scene_running("B")):
                for c in "AB":
                    ok, t = lua(c, FADE_FIX, 10)
                    print(f"   {c}: {t.strip()[:60]}")
            dur = time.time() - t0
            if stop_enemy and enemy_near():
                print(f"\n== enemy out near the players ({enemy_near()[:120]}) after {flow} {cur} -> {now_node}: stopping here")
                break
            if stop_boss and boss_out():
                print(f"\n== boss out ({boss_out()}) after {flow} {cur} -> {now_node}: stopping here")
                break
            # B walks to A (so both are in the same place for what comes next), then compare
            ok, pos = lua("A", 'local p = B.player():call("get_Transform"):call("get_Position") return string.format("%.2f, %.2f, %.2f", p.x + 1.2, p.y, p.z)')
            # only when B is really behind (> 15 m, or another floor): every teleport of the background copy is
            # a loading fade, and the walker's warp after every step cost 4 s and once locked B's pause menu
            okb, posb = lua("B", 'local p = B.player():call("get_Transform"):call("get_Position") return string.format("%.2f, %.2f, %.2f", p.x, p.y, p.z)')
            far = True
            if ok and okb and "," in pos and "," in posb:
                try:
                    (ax, ay, az), (bx, by, bz) = [map(float, v.split(",")) for v in (pos, posb)]
                    far = ((ax - bx) ** 2 + (az - bz) ** 2) ** 0.5 > 15 or abs(ay - by) > 3
                except ValueError:
                    far = True
            # (never out of its own chapter: its end never came then, Chapter3_122, 2026-12-27)
            same = lua("A", "return tostring(coop8_current_chapter())")[1].strip() == lua("B", "return tostring(coop8_current_chapter())")[1].strip()
            if ok and "," in pos and far and same:
                lua("B", f"return B.warp({pos})")
                time.sleep(4)          # the area around B streams in
            sa, sb = snap("A"), snap("B")
            if sa is None or sb is None:
                issues.append((f"{flow} {cur}", "no answer after the step: " + ("A" if sa is None else "B"))); break
            la, lb = lua("A", "return SR.take()")[1], lua("B", "return SR.take()")[1]
            changed = diff(pre_a, sa)
            alld = [d for d in diff(sa, sb) if d[0] != "player"]
            # loaded in one game and not (yet) in the other: the bots stand 1.2 m apart and areas stream in on their
            # own time, so that is counted but not listed. A real difference is a thing both games have, in two states.
            only_one = [d for d in alld if d[0] in ("door", "interact", "prop", "scene", "enemyobj") and ("None" in (str(d[2]), str(d[3])))]
            differ = [d for d in alld if d not in only_one]
            rec = {"chapter": ch, "flow": flow, "from": cur, "to": now_node, "how": how, "seconds": round(dur, 1), "stuck": stuck,
                   "log_a": la.splitlines(), "log_b": lb.splitlines(), "changed_in_a": changed, "a_vs_b": differ, "loaded_in_one_only": only_one,
                   "pos_a": sa.get(("player", "pos")), "pos_b": sb.get(("player", "pos"))}
            out.write(json.dumps(rec) + "\n"); out.flush()
            print(f"\n== {flow} {cur} -> {now_node} [{how}] {dur:.0f} s; A at {rec['pos_a']}; changed {len(changed)}, A vs B {len(differ)} (+{len(only_one)} loaded in one only)"
                  + (f" STUCK {stuck}" if stuck else ""))
            if la.strip():
                print("   A: " + "; ".join(rec["log_a"])[:300])
            if lb.strip() != la.strip():
                print("   B: " + "; ".join(rec["log_b"])[:300])
            for k in changed[:14]:
                if k[0] not in ("flow", "prog", "player"):
                    print(f"   changed  {k[0]} {k[1]}: {k[2]} -> {k[3]}")
            for k in differ[:20]:
                print(f"   DIFFERS  {k[0]} {k[1]}: A={k[2]} B={k[3]}")
            if differ:
                issues.append((f"{flow} {cur}->{now_node}", f"{len(differ)} differences"))
            if stuck and "crash" in stuck:
                issues.append((f"{flow} {cur}", stuck)); break
            if stuck:       # some scenes are states you play in (carrying the baby): note it and go on
                issues.append((f"{flow} {cur}", stuck))
            if now_node == cur:
                issues.append((f"{flow} {cur}", "didn't advance even when pushed"))
                forced[(flow, cur)] = forced.get((flow, cur), 0) + 5
    for (c, name, kind, ours), (_, drawn, hidden) in sorted(bodies.items(), key=lambda x: x[1][0]):
        print(f"  BODY {'SHOWN' if drawn else 'hidden'} {c} {name} {'can be skipped' if kind == 'skip' else 'played in'} ours={ours}: drawn {drawn}, hidden {hidden}")
    print(f"\nresults: {os.path.basename(path)}\nissues: {issues or 'none'}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
