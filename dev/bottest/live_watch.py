"""live_watch.py (dev only): while the owner plays copy A and the bot plays copy B, compare the two games every
PERIOD s (read-only Lua in both) and append what differs to results/live_watch.log. Things loaded in one game only
are counted, not listed. Stop with Ctrl+C or by killing the process."""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots
PERIOD = 30
SNAP = open(os.path.join(HERE, "snip", "watch_snap.lua"), encoding="utf-8").read()
LOG = os.path.join(HERE, "results", "live_watch.log")


def snap(c):
    ok, text = v8bots.lua(c, SNAP, 20)
    if not ok:
        return None
    d = {}
    for line in text.splitlines():
        if "\t" in line:
            k, v = line.split("\t", 1)
            d[k] = v
    return d


def main():
    os.makedirs(os.path.dirname(LOG), exist_ok=True)
    seen = {}
    while True:
        a, b = snap("A"), snap("B")
        stamp = time.strftime("%H:%M:%S")
        with open(LOG, "a", encoding="utf-8") as f:
            if a is None or b is None:
                f.write(f"{stamp} no answer from {'A' if a is None else 'B'}\n")
            else:
                if a.get("scene") == "true" or b.get("scene") == "true":
                    f.write(f"{stamp} scene running (A {a.get('scene')}, B {b.get('scene')}); skipped\n")
                else:
                    keys = [k for k in set(a) | set(b) if k not in ("pos", "scene")]
                    one = [k for k in keys if (k in a) != (k in b)]
                    def same(k):
                        # a spawn point finished in one game and never out in the other: nothing to see in either
                        if k.startswith("enemy ") and {a[k], b[k]} <= {"-", "out,done", "-,done"} and ("-" in (a[k], b[k]) or "done" in a[k] and "done" in b[k]):
                            return True
                        return a[k] == b[k]
                    diff = sorted(k for k in keys if k in a and k in b and not same(k))
                    f.write(f"{stamp} A at {a.get('pos')} B at {b.get('pos')}: {len(diff)} differ, {len(one)} loaded in one only\n")
                    for k in diff:
                        n = seen.get(k, 0) + 1
                        seen[k] = n
                        f.write(f"    {k}: A={a[k]} B={b[k]}  (seen {n}x)\n")
        time.sleep(PERIOD)


if __name__ == "__main__":
    main()
