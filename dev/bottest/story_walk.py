"""story_walk.py: bot A steps a story flow number by number; bot B must follow through the mod (dev only).

The story is app.LevelFlowManager's named numbers (c02_1_Main = 100, 200, ...). For each step A sets the number with
the game's own requestChangeProgressiveNumber; we wait until neither game is in a scene, then snapshot both
(story_lib.lua) and compare. What each step did (scenes asked for, objectives, enemies woken, doors, items) is the
catalog of the chapter; every A-vs-B difference is something the mod doesn't share yet.

    python -I story_walk.py c02_1_Main 200 300 400 ...     (no numbers: every step above the current one)
"""
import json, os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots
from story_run import src, lua, alive, snap, diff, event_running

STEP_WAIT = 240


def busy(c):
    ok, text = lua(c, 'local s = sdk.get_managed_singleton("app.SceneTransitionManager") '
                      'return tostring(coop8_event_running and coop8_event_running()) .. " " .. tostring(s and s:call("get_isRunningTransition"))', 10)
    return (not ok) or "true" in text


def main(argv):
    flow = argv[1]
    max_steps = int(argv[2]) if len(argv) > 2 else 60
    if alive() != 2:
        print("need both copies running")
        return 1
    for c in "AB":
        for f in ("bot_prelude.lua", "story_lib.lua"):
            ok, text = lua(c, src(f))
            if not ok:
                print(c, f, text)
                return 1
    os.makedirs(os.path.join(HERE, "results"), exist_ok=True)
    path = os.path.join(HERE, "results", time.strftime(f"walk_{flow}_%Y%m%d_%H%M%S.jsonl"))
    issues = []
    for c in "AB":
        lua(c, "return SR.take()")
    with open(path, "w", encoding="utf-8") as out:
        for _ in range(max_steps):
            ok, text = lua("A", f'return SR.next_node("{flow}")')
            cur, nxt = (text.split() + ["?", "?"])[:2]
            if not ok or nxt in ("nil", "gone", "?"):
                print(f"\n{flow}: stopped at node {cur} (next: {nxt})")
                break
            pre_a = snap("A")
            if pre_a is None:
                issues.append((cur, "A doesn't answer")); break
            t0 = time.time()
            lua("A", f'return SR.send_next("{flow}")')
            time.sleep(4)
            stuck = None
            while busy("A") or busy("B"):
                if time.time() - t0 > STEP_WAIT:
                    stuck = "still in a scene after %d s" % STEP_WAIT; break
                if alive() != 2:
                    stuck = "a copy is gone (crash?)"; break
                time.sleep(1)
            time.sleep(3)
            dur = time.time() - t0
            sa, sb = snap("A"), snap("B")
            if sa is None or sb is None:
                issues.append((nxt, "no answer after the step: " + ("A" if sa is None else "B"))); break
            la, lb = lua("A", "return SR.take()")[1], lua("B", "return SR.take()")[1]
            changed = diff(pre_a, sa)
            differ = [d for d in diff(sa, sb) if d[0] != "player"]
            rec = {"flow": flow, "from": cur, "step": nxt, "seconds": round(dur, 1), "stuck": stuck, "log_a": la.splitlines(), "log_b": lb.splitlines(),
                   "changed_in_a": changed, "a_vs_b": differ, "pos_a": sa.get(("player", "pos")), "pos_b": sb.get(("player", "pos"))}
            out.write(json.dumps(rec) + "\n"); out.flush()
            print(f"\n== {flow} {cur} -> {nxt}: {dur:.0f} s, A at {rec['pos_a']}, B at {rec['pos_b']}; changed in A {len(changed)}, A vs B {len(differ)}"
                  + (f" STUCK {stuck}" if stuck else ""))
            print("   A log: " + "; ".join(rec["log_a"])[:400])
            print("   B log: " + "; ".join(rec["log_b"])[:400])
            for k in changed[:30]:
                print(f"   changed  {k[0]} {k[1]}: {k[2]} -> {k[3]}")
            for k in differ[:30]:
                print(f"   DIFFERS  {k[0]} {k[1]}: A={k[2]} B={k[3]}")
            if differ:
                issues.append((nxt, f"{len(differ)} differences"))
            if stuck:
                issues.append((nxt, stuck)); break
            if sa.get(("flow", flow)) != nxt:
                print(f"   (A's flow is on {sa.get(('flow', flow))}, not {nxt})")
    print(f"\nresults: {os.path.basename(path)}\nissues: {issues or 'none'}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
