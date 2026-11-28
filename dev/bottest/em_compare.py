"""em_compare.py: how well do the two games agree on their enemies right now? (dev only)
    python -I em_compare.py [rounds] [seconds between]
Per round: enemies out in A / in B / in both, who runs them, and for the shared ones the distance between the two
copies and whether they play the same clip."""
import os, sys, time, math
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots
from story_run import src


def grab(c):
    ok, text = v8bots.lua(c, src(os.path.join("snip", "em_pos.lua")), 20)
    out = {}
    if not ok:
        return None
    for line in text.splitlines():
        p = line.split()
        if len(p) >= 8 and p[4] == "clip":
            out[p[0]] = {"pos": (float(p[1]), float(p[2]), float(p[3])), "clip": p[5], "role": "puppet" if "PUPPET" in line else "runs", "hp": line.rsplit("hp=", 1)[-1]}
    return out


def main(argv):
    rounds = int(argv[1]) if len(argv) > 1 else 1
    gap = float(argv[2]) if len(argv) > 2 else 5
    for r in range(rounds):
        a, b = grab("A"), grab("B")
        if a is None or b is None:
            print("a copy doesn't answer"); return 1
        both = sorted(set(a) & set(b))
        ds = [math.dist(a[i]["pos"], b[i]["pos"]) for i in both]
        same_clip = sum(1 for i in both if a[i]["clip"] == b[i]["clip"])
        hp_same = sum(1 for i in both if a[i]["hp"] == b[i]["hp"])
        roles = {}
        for i in both:
            k = a[i]["role"] + "/" + b[i]["role"]
            roles[k] = roles.get(k, 0) + 1
        print(f"{time.strftime('%H:%M:%S')} out: A {len(a)} B {len(b)} both {len(both)} | apart: mean {sum(ds) / len(ds) if ds else 0:.2f} m max {max(ds) if ds else 0:.2f} m"
              f" | same clip {same_clip}/{len(both)} same hp {hp_same}/{len(both)} | A/B roles {roles}"
              + (f" | only A: {sorted(set(a) - set(b))[:4]}" if set(a) - set(b) else "") + (f" | only B: {sorted(set(b) - set(a))[:4]}" if set(b) - set(a) else ""), flush=True)
        if r + 1 < rounds:
            time.sleep(gap)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
