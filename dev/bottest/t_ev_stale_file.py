"""t_ev_stale_file.py (dev test, two bots, audit 2026-12-18): a game's events go out when an EARLIER run of the game
left its coopnet_ev_out.txt behind with higher ids.

Up to v0.5.16 Lua numbered its events from (os.time() % 1000000) * 1000, which starts again from 0 every 11.57 days,
and CoopNet took the highest id in the file the last run left as "sent before": in the first run after such a moment
every event that game sent was skipped, all run long, with nothing in the log (its moves and snapshots still went).
The bots never showed it: start_pair.py deletes the file.

Here B's file is planted with ids far above this run's, dated a month back, and B's CoopNet started again (as at a
game start: it looks at the file once, at its start). B then sends N numbered events.
PASS: A gets all N, in order, none twice.

    python -I t_ev_stale_file.py            this repo's CoopNet.cs on B
    python -I t_ev_stale_file.py old        v0.5.16's on B: FAILS (A gets none) - the bug, to see the test bite
"""
import os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
from t_snap_split import lua, linked, plugin_path, reload_plugin  # noqa: E402
from t_snap_compat import put_plugin  # noqa: E402
_argv, sys.argv = sys.argv, sys.argv[:1]        # (t_ev_reliable reads its own N from the command line)
from t_ev_reliable import ARM_LUA, SEND_LUA, COUNT_LUA  # noqa: E402
sys.argv = _argv
REPO = os.path.dirname(os.path.dirname(HERE))
N = 20
PLANT = "9000000000000001\tztest planted 1\n9000000000000002\tztest planted 2\n"


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    old = len(sys.argv) > 1 and sys.argv[1] == "old"
    for c in "AB":
        if not linked(c):
            print("SKIP %s doesn't see its friend: start both and link them first" % c)
            return 2
    with open(os.path.join(REPO, "reframework", "plugins", "source", "CoopNet.cs"), "rb") as f:
        repo_plugin = f.read()
    plugin = repo_plugin
    if old:
        plugin = subprocess.run(["git", "-C", REPO, "show", "v0.5.16:reframework/plugins/source/CoopNet.cs"],
                                capture_output=True, check=True).stdout
    ev_out = os.path.join(v8bots.data_dir("B"), "coopnet_ev_out.txt")
    try:
        with open(plugin_path("A"), "rb") as f:
            a_now = f.read()
        if a_now != repo_plugin and not put_plugin("A", repo_plugin):
            print("SKIP A's plugin didn't start")
            return 2
        planted = False
        for attempt in range(4):
            with open(ev_out + ".plant", "w", encoding="utf-8", newline="\n") as f:
                f.write(PLANT)
            month = time.time() - 30 * 86400
            os.utime(ev_out + ".plant", (month, month))
            os.replace(ev_out + ".plant", ev_out)
            with open(plugin_path("B"), "rb") as f:
                same = f.read() == plugin
            ok = reload_plugin("B") is not None if same else put_plugin("B", plugin)
            if not ok:
                print("SKIP B's plugin didn't start again")
                return 2
            # still the planted file when the plugin looked (B's own Lua writes the file whole whenever it sends)?
            try:
                with open(ev_out, encoding="utf-8") as f:
                    now_text = f.read()
            except FileNotFoundError:
                now_text = None
            if now_text is None or now_text == PLANT:
                planted = True
                print("planted file at B's plugin start: %s" % ("deleted by the plugin" if now_text is None else "still there"))
                break
            print("B's game wrote its events over the planted file before the plugin started: again")
        if not planted:
            print("SKIP the planted file never lasted till the plugin's start")
            return 2
        end = time.time() + 30
        while time.time() < end and not (linked("A") and linked("B")):
            time.sleep(1)
        time.sleep(6)      # each plugin hears the other say what it can do (every 2 s)
        tag = str(int(time.time()))
        print("receiver:", lua("A", ARM_LUA % tag))
        print("sent by B:", lua("B", SEND_LUA % (N, tag)))
        t0, got = time.time(), None
        while time.time() - t0 < 15:
            r = lua("A", COUNT_LUA % N).split()
            got = [int(x) for x in r] if len(r) == 4 else None
            if got and got[0] >= N:
                break
            time.sleep(1)
        st = v8bots.read_status("B")
        print("A got %s of B's %d events (twice, out of order, missing: %s) | B's status evSent=%s evE2Sent=%s" % (
            got[0] if got else "?", N, " ".join(str(x) for x in got[1:]) if got else "?", st.get("evSent"), st.get("evE2Sent")))
        if not got or got[0] != N or got[1] or got[2] or got[3]:
            print("FAIL A got %s of %d: B's events were skipped after an earlier run's file" % (got[0] if got else "?", N))
            return 1
        print("PASS all %d of B's events arrived though an earlier run's file with higher ids lay there" % N)
        return 0
    finally:
        lua("A", "if T_EVR then T_EVR.on = false end return 'off'")
        if old:
            print("B's plugin put back:", "repo's" if put_plugin("B", repo_plugin) else "NOT STARTED - copy CoopNet.cs to B again")


if __name__ == "__main__":
    sys.exit(main())
