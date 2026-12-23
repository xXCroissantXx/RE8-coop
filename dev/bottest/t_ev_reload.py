"""t_ev_reload.py (dev test, two bots, 2026-12-23): CoopNet started again in a running game sends nothing twice.
Lua's events go through a file both keep open (coopnet_ev_out.dat), emptied at each start of CoopNet, and Lua writes its newest
200 lines whole each time: a CoopNet that doesn't know what was sent sends them all again. B sends 20 numbered events, then one more
after each of: a reload; two reloads with nothing sent between; an older CoopNet put back (v0.6.2, it reads coopnet_ev_out.txt);
this repo's again; a reload while Lua still wrote to the .txt. PASS: A gets each once, in order.

    python -I t_ev_reload.py
"""
import os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
from t_snap_split import lua, linked, plugin_path, reload_plugin  # noqa: E402
from t_snap_compat import put_plugin  # noqa: E402
_argv, sys.argv = sys.argv, sys.argv[:1]
from t_ev_reliable import ARM_LUA, SEND_LUA, COUNT_LUA  # noqa: E402
sys.argv = _argv
REPO = os.path.dirname(os.path.dirname(HERE))
sent = 0


def wait_link():
    end = time.time() + 30
    while time.time() < end and not (linked("A") and linked("B")):
        time.sleep(0.5)
    time.sleep(5)          # (each plugin hears the other say what it takes, every 2 s; an older one waits 3 s)


def check(tag, what):
    """one more event from B; what A has then"""
    global sent
    sent += 1
    lua("B", "return tostring(coop8_send_events({ 'ztest %s %d' }))" % (tag, sent))
    got, end = [], time.time() + 12
    while time.time() < end:
        got = [int(x) for x in lua("A", COUNT_LUA % sent).split()]
        if got[0] >= sent:
            time.sleep(1.5)
            got = [int(x) for x in lua("A", COUNT_LUA % sent).split()]
            break
        time.sleep(0.5)
    ok = got == [sent, 0, 0, 0]
    print("%s %s: A has %s of %d (twice, out of order, missing: %s) evInPlace=%s" % ("ok  " if ok else "FAIL", what, got[0], sent,
          " ".join(map(str, got[1:])), v8bots.read_status("B").get("evInPlace")), flush=True)
    lua("A", "T_EVR.got = {} for i = 1, %d do T_EVR.got[i] = i end return 'reset'" % sent)      # (each step judged alone)
    return ok


def main():
    global sent
    sys.stdout.reconfigure(encoding="utf-8")
    if not (linked("A") and linked("B")):
        print("SKIP start both and link them first")
        return 2
    with open(os.path.join(REPO, "reframework", "plugins", "source", "CoopNet.cs"), "rb") as f:
        ours = f.read()
    old = subprocess.run(["git", "-C", REPO, "show", "v0.6.2:reframework/plugins/source/CoopNet.cs"], capture_output=True, check=True).stdout
    ok = True
    try:
        for c in "AB":
            with open(plugin_path(c), "rb") as f:
                same = f.read() == ours
            if not same and not put_plugin(c, ours):
                print("SKIP %s's plugin didn't start" % c)
                return 2
        wait_link()
        tag = str(int(time.time()))
        lua("A", ARM_LUA % tag)
        lua("B", SEND_LUA % (20, tag))
        sent = 20
        time.sleep(1)
        ok &= check(tag, "in place")
        for what, steps in (("a reload", ["r"]), ("two reloads", ["r", "r"]), ("v0.6.2's put back", [old]), ("this one again", [ours]),
                            ("on the .txt, reloaded", ["txt", "r"])):
            for s in steps:
                if s == "txt":
                    lua("B", "coop8_link_e_keep = coop8_link.ev_says coop8_link.ev_says = false coop8_link.names.e = 'none.dat' coop8_link.e = nil return 'txt'")
                    ok &= check(tag, "Lua on the .txt")
                elif (reload_plugin("B") if s == "r" else put_plugin("B", s)) in (None, False):
                    print("SKIP B's plugin didn't start again")
                    return 2
            wait_link()
            ok &= check(tag, what)
        print("PASS every event once" if ok else "FAIL events sent again after CoopNet started again")
        return 0 if ok else 1
    finally:
        lua("A", "if T_EVR then T_EVR.on = false end return 'off'")
        lua("B", "coop8_link.names.e = 'coopnet_ev_out.dat' coop8_link.et = nil return 'back'")
        with open(plugin_path("B"), "rb") as f:
            same = f.read() == ours
        if not same:
            print("B's own plugin back:", put_plugin("B", ours))


if __name__ == "__main__":
    sys.exit(main())
