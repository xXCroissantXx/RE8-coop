"""t_ev_compat.py (dev test, two bots): a friend with an older CoopNet still gets our events, and we get theirs.
Since 2026-12-05 CoopNet sends events in quick packets ("R8E2") only to a friend whose plugin says it takes them so
("R8K2"); an older plugin gets them on the reliable channel ("R8E1"), as before, once it has had 3 s to say otherwise.
Bot A gets an older CoopNet.cs (from a git ref, the v0.5.8 release by default); bot B keeps this repo's. The link is the
plain udp one (no simulated trouble: an older plugin has only Steam's reliable channel for events). Each bot sends N
numbered events. PASS: each gets all N of the other's, in order, none twice; B sent its own the old way (evE1Sent) and
none in quick packets; then A gets this repo's plugin back.

    python -I t_ev_compat.py [git ref] [N]
"""
import os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
from t_snap_split import lua, linked, plugin_path  # noqa: E402
from t_snap_compat import put_plugin  # noqa: E402
from t_ev_reliable import ARM_LUA, SEND_LUA, COUNT_LUA  # noqa: E402
REPO = os.path.dirname(os.path.dirname(HERE))
REF = sys.argv[1] if len(sys.argv) > 1 else "v0.5.8"
N = int(sys.argv[2]) if len(sys.argv) > 2 else 100
WAIT = 30.0


def counts(c):
    r = lua(c, COUNT_LUA % N).split()
    return [int(x) for x in r] if len(r) == 4 else None


def main():
    for c in "AB":
        if not linked(c):
            print("SKIP %s doesn't see its friend: start both and link them first" % c)
            return 2
    r = subprocess.run(["git", "-C", REPO, "show", REF + ":reframework/plugins/source/CoopNet.cs"], capture_output=True)
    if r.returncode != 0 or not r.stdout:
        print("SKIP no CoopNet.cs at %s" % REF)
        return 2
    with open(os.path.join(REPO, "reframework", "plugins", "source", "CoopNet.cs"), "rb") as f:
        own = f.read()
    with open(plugin_path("B"), "rb") as f:
        b_has = f.read()
    if b_has != own and not put_plugin("B", own):
        print("SKIP B's plugin (this repo's) didn't start")
        return 2
    restored = False
    try:
        if not put_plugin("A", r.stdout):
            print("FAIL A's CoopNet.cs from %s didn't start" % REF)
            return 1
        print("A runs the CoopNet.cs of", REF)
        end = time.time() + 30
        while time.time() < end and not (linked("A") and linked("B")):
            time.sleep(1)
        # B heard A's own plugin say "R8K2" just before: quick ones go to it for EvSend.GiveUpMs (30 s) after
        # (10 s before the audit of 2026-12-18, E6: a quiet spell that long sent everything again the old way)
        time.sleep(32)
        tag = str(int(time.time()))
        print("receivers:", lua("A", ARM_LUA % tag), lua("B", ARM_LUA % tag))
        s0 = v8bots.read_status("B")
        print("sent: A", lua("A", SEND_LUA % (N, tag)), "| B", lua("B", SEND_LUA % (N, tag)))
        t0 = time.time()
        got = {}
        while time.time() - t0 < WAIT:
            got = {c: counts(c) for c in "AB"}
            if all(g and g[0] >= N for g in got.values()):
                break
            time.sleep(1)
        took = time.time() - t0
        time.sleep(2)
        got = {c: counts(c) for c in "AB"}
        s1 = v8bots.read_status("B")

        def delta(k):
            try:
                return int(s1.get(k, 0)) - int(s0.get(k, 0))
            except ValueError:
                return -1
        fails = []
        for c, other in (("A", "B"), ("B", "A")):
            g = got[c]
            print("%s got %s of %s's %d (twice, out of order, missing: %s)" % (c, g[0] if g else "?", other, N,
                  " ".join(str(x) for x in g[1:]) if g else "?"))
            if not g or g[0] != N or g[1] or g[2] or g[3]:
                fails.append("%s didn't get all of %s's in order once (%s)" % (c, other, g))
        e1, e2 = delta("evE1Sent"), delta("evE2Sent")
        print("B (this repo's plugin) sent %d the old way, %d in quick packets; it says the friend takes quick ones: %s"
              % (e1, e2, s1.get("evE2On")))
        if e1 < N or e2 != 0:
            fails.append("B sent %d the old way and %d in quick packets to an older plugin" % (e1, e2))
        restored = put_plugin("A", own)
        print("A's own plugin back:", "started" if restored else "NOT STARTED")
        if not restored:
            fails.append("A's own plugin didn't start again")
        if fails:
            print("FAIL " + "; ".join(fails))
            return 1
        print("PASS a friend with %s's CoopNet: %d events each way, all in, in order, none twice, in %.1f s" % (REF, N, took))
        return 0
    finally:
        for c in "AB":
            lua(c, "if T_EVR then T_EVR.on = false end return 'off'")
        if not restored:
            print("A's own plugin back:", "started" if put_plugin("A", own) else "NOT STARTED - put its CoopNet.cs back")


if __name__ == "__main__":
    sys.exit(main())
