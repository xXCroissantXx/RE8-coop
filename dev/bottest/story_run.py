"""story_run.py: two bots play story scenes in order (dev only). Modelled on Molded Together's RE7 story_run.py.

Copy A (host) asks the game for each scene; copy B follows through the mod (coop8_story.lua). After every scene
both games are snapshotted (story_lib.lua SR.snap) and compared:
  what the scene changed in A; whether B ended in the same state; scenes stuck; crashes.

    python -I story_run.py c10e001_00 c10e001_01 ...      (default: the prologue's scenes in name order)
Writes results/story_<time>.jsonl and prints a summary.
"""
import json, os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots

PROLOGUE = ["c10e001_00", "c10e001_01", "c10e050_00", "c10e050_01", "c10e050_02", "c10e200_01", "c10e200_02", "c10e300_00"]
IGNORE_KINDS = set()          # kinds never compared between the games
SCENE_WAIT = 300


def src(name):
    with open(os.path.join(HERE, name), encoding="utf-8") as f:
        return f.read().lstrip("﻿")


def lua(c, code, timeout=30):
    ok, text = v8bots.lua(c, code, timeout)
    return ok, text


def alive():
    out = subprocess.run(["tasklist", "/FI", "IMAGENAME eq re8.exe"], capture_output=True, text=True).stdout
    return min(2, out.count("re8.exe"))      # (a third and fourth copy may be up as well)


def snap(c):
    ok, text = lua(c, "return SR.snap()", 30)
    if not ok:
        return None
    d = {}
    for line in text.splitlines():
        p = line.split("\t")
        if len(p) == 3:
            d[(p[0], p[1])] = p[2]
    return d


def setup():
    for c in "AB":
        for f in ("bot_prelude.lua", "story_lib.lua"):
            ok, text = lua(c, src(f))
            if not ok:
                print(f"copy {c}: {f}: {text}")
                return False
    return True


def play(scene):
    code = f'EVENT_NAME = "{scene}"\n' + src(os.path.join("snip", "play_event.lua"))
    return lua("A", code)


def event_running(c):
    ok, text = lua(c, 'local g = B.find_all("app.GameEventManager")[1] return tostring(g and g:call("isRunningEvent(System.Boolean)", false))', 10)
    return ok and text.strip() == "true"


def diff(a, b, kinds=None):
    out = []
    for k in sorted(set(a) | set(b)):
        if k[0] in IGNORE_KINDS or (kinds and k[0] not in kinds):
            continue
        if a.get(k) != b.get(k):
            out.append((k[0], k[1], a.get(k), b.get(k)))
    return out


def main(argv):
    scenes = [a for a in argv[1:] if not a.startswith("-")] or PROLOGUE
    os.makedirs(os.path.join(HERE, "results"), exist_ok=True)
    path = os.path.join(HERE, "results", time.strftime("story_%Y%m%d_%H%M%S.jsonl"))
    if alive() != 2 or not setup():
        print("need both copies running in the game")
        return 1
    issues = []
    with open(path, "w", encoding="utf-8") as out:
        for scene in scenes:
            pre_a, pre_b = snap("A"), snap("B")
            if pre_a is None or pre_b is None:
                issues.append((scene, "no answer before the scene"))
                break
            if ("scene", scene) not in pre_a:
                print(f"{scene}: not loaded in A, skipped")
                out.write(json.dumps({"scene": scene, "skipped": "not loaded"}) + "\n")
                continue
            t0 = time.time()
            ok, text = play(scene)
            started_b = False
            stuck = None
            time.sleep(1.0)
            while True:
                ra, rb = event_running("A"), event_running("B")
                started_b = started_b or rb
                if not ra and not rb and time.time() - t0 > 3:
                    break
                if time.time() - t0 > SCENE_WAIT:
                    stuck = f"still running after {SCENE_WAIT} s (A={ra} B={rb})"
                    break
                if alive() != 2:
                    stuck = "a copy is gone (crash?)"
                    break
                time.sleep(1.0)
            dur = time.time() - t0
            time.sleep(3)
            sa, sb = snap("A"), snap("B")
            if sa is None or sb is None:
                issues.append((scene, "no answer after the scene"))
                break
            changed = diff(pre_a, sa)
            differ = diff(sa, sb)
            rec = {"scene": scene, "seconds": round(dur, 1), "request": text.strip(), "b_played": started_b, "stuck": stuck,
                   "changed_in_a": changed, "a_vs_b": differ}
            out.write(json.dumps(rec) + "\n")
            out.flush()
            print(f"{scene}: {dur:.0f} s, B played={started_b}, changed in A: {len(changed)}, A vs B differences: {len(differ)}"
                  + (f", STUCK: {stuck}" if stuck else ""))
            for k in changed[:12]:
                print(f"    changed  {k[0]} {k[1]}: {k[2]} -> {k[3]}")
            for k in differ[:12]:
                print(f"    DIFFERS  {k[0]} {k[1]}: A={k[2]} B={k[3]}")
            if stuck:
                issues.append((scene, stuck))
                break
            if not started_b:
                issues.append((scene, "B never played it"))
            if differ:
                issues.append((scene, f"{len(differ)} differences"))
    print(f"\nresults: {path}\nissues: {issues or 'none'}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
