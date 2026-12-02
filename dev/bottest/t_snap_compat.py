"""t_snap_compat.py (dev test, two bots): a friend with an older CoopNet still gets a big fight's snapshots.
Since 2026-12-02 CoopNet sends its snapshots in quick parts ("R8S2") only to a friend whose plugin says every 2 s that it
can put them together ("R8K1"). An older plugin drops parts, so it must get each snapshot whole ("R8S1"), as before.
Bot A gets an older CoopNet.cs (from a git ref, the v0.5.6 release by default); bot B keeps its own. B pads its snapshots
to t_snap_split.py's PAD bytes (over 1200, as in a big fight) for WATCH s, over the plain udp link.
PASS: B sends no parts (snapPartsOn=0, snapParts the same) and A receives what B sends (the counts within two seconds'
worth: each status file is written once a second), its plugin still running; then A gets its own plugin back and both
send parts again (snapPartsOn=1) within 10 s.

    python -I t_snap_compat.py [git ref] [watch seconds]
"""
import os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
from t_snap_split import PAD, PAD_LUA, lua, linked, plugin_path, log_path, log_since  # noqa: E402
REPO = os.path.dirname(os.path.dirname(HERE))
REF = sys.argv[1] if len(sys.argv) > 1 else "v0.5.6"
WATCH = float(sys.argv[2]) if len(sys.argv) > 2 else 30.0


def put_plugin(c, data):
    """A CoopNet.cs written whole, then renamed over the bot's (REFramework never compiles half a file); True once the
    plugin says it started."""
    mark = os.path.getsize(log_path(c))
    dst = plugin_path(c)
    with open(dst + ".tmp", "wb") as f:
        f.write(data)
    os.replace(dst + ".tmp", dst)
    end = time.time() + 40
    while time.time() < end:
        new = log_since(c, mark)
        if "error CS" in new or "Failed to compile" in new:
            return False
        if "[CoopNet] started" in new:
            return True
        time.sleep(0.5)
    return False


def parts_on(c):
    return v8bots.read_status(c).get("snapPartsOn") == "1"


def main():
    for c in "AB":
        if not linked(c):
            print("SKIP %s doesn't see its friend: start both and link them first" % c)
            return 2
    r = subprocess.run(["git", "-C", REPO, "show", REF + ":reframework/plugins/source/CoopNet.cs"], capture_output=True)
    if r.returncode != 0 or not r.stdout:
        print("SKIP no CoopNet.cs at %s" % REF)
        return 2
    with open(plugin_path("A"), "rb") as f:
        own = f.read()
    restored = False
    try:
        if not put_plugin("A", r.stdout):
            print("FAIL A's CoopNet.cs from %s didn't start" % REF)
            return 1
        print("A runs the CoopNet.cs of", REF)
        time.sleep(12)   # B heard A's last "R8K1" just before: parts go on for 10 s after it
        print("B pads its snapshots to", lua("B", PAD_LUA % PAD), "bytes")
        time.sleep(2)
        b0, a0 = v8bots.read_status("B"), v8bots.read_status("A")
        time.sleep(WATCH)
        b1, a1 = v8bots.read_status("B"), v8bots.read_status("A")
        size = lua("B", "return tostring(#(coop8_snap_text or ''))")
        lua("B", "T_SNAP_PAD = 0 if T_SNAP_OUT then T_SNAP_OUT.pad = 0 end return 'pad off'")

        def delta(s0, s1, k):
            try:
                return int(s1.get(k, 0)) - int(s0.get(k, 0))
            except ValueError:
                return -1
        sent, parts, recv = delta(b0, b1, "snapSent"), delta(b0, b1, "snapParts"), delta(a0, a1, "snapRecv")
        print("B's snapshot: %s bytes; B sent %d, %d in parts (snapPartsOn=%s); A received %d, its plugin %s, bad packets +%d"
              % (size, sent, parts, b1.get("snapPartsOn"), recv, a1.get("state"), delta(a0, a1, "bad")))
        fails = []
        if not size.isdigit() or int(size) <= 1200:
            fails.append("B's snapshots aren't over 1200 bytes (%s)" % size)
        if sent < WATCH * 7:
            fails.append("B sent %d snapshots in %.0f s (want %d or more)" % (sent, WATCH, int(WATCH * 7)))
        if parts != 0 or b1.get("snapPartsOn") != "0":
            fails.append("B sent parts to a plugin that can't put them together (%d)" % parts)
        # each plugin writes its status once a second, so either count can be up to a second behind: allow two seconds'
        # worth (2026-12-02: 242 of 256 one run, 261 of 248 another; an old plugin that drops them gets none)
        if recv < sent - 2 * sent / WATCH:
            fails.append("A received %d of %d" % (recv, sent))
        if a1.get("state") != "running":
            fails.append("A's plugin: %s" % a1.get("state"))
        restored = put_plugin("A", own)
        end = time.time() + 10
        while time.time() < end and not (parts_on("A") and parts_on("B")):
            time.sleep(0.5)
        both = parts_on("A") and parts_on("B")
        print("A's own plugin back:", "started" if restored else "NOT STARTED", "| parts on again:", both)
        if not restored or not both:
            fails.append("parts didn't come back on after A got its own plugin back")
        if fails:
            print("FAIL " + "; ".join(fails))
            return 1
        print("PASS a friend with %s's CoopNet gets big snapshots whole, none in parts; parts again once both can" % REF)
        return 0
    finally:
        lua("B", "T_SNAP_PAD = 0 if T_SNAP_OUT then T_SNAP_OUT.pad = 0 end return 'pad off'")
        if not restored:
            print("A's own plugin back:", "started" if put_plugin("A", own) else "NOT STARTED - put its CoopNet.cs back")


if __name__ == "__main__":
    sys.exit(main())
