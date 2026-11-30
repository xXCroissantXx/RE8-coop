"""t_load_quiet.py (dev test, two bots): loading a save in third person leaves no engine exception in the log.

Found 2026-11-30 (bots): each third-person load logged about a dozen "Internal game exception thrown in
REMethodDefinition::invoke for app.PlayerBaseTPS`1<...>.get_equipWeaponObject": the weapon sync asked the player for
the gun in hand while the load was building the player. A player who sends us a log after a few loads has dozens of
these, and a real problem is harder to see among them.

    python -I t_load_quiet.py          (bot A, third person, loads slot 3; bot B connected)

PASS: no "Internal game exception" line in A's log from the load until QUIET_WATCH s after it, except the one known
check: coop8_weapons.lua finds the friend's gun model gone after a load by asking it for its transform (one
via.GameObject.get_Transform, logged right before "friend's weapon was taken away by a load"); a gone object can't be
told apart without asking it.
"""
import os
import re
import subprocess
import sys
import time
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402

QUIET_WATCH = 10.0
LOG_A = os.path.join(v8bots.COPIES["A"], "re2_framework_log.txt")


def main():
    start = os.path.getsize(LOG_A)
    r = subprocess.run([sys.executable, "-I", os.path.join(HERE, "load_slot.py"), "A", "3", "tps"], capture_output=True, text=True,
                       timeout=300)
    loaded = (r.stdout.strip().splitlines() or ["?"])[-1]
    time.sleep(QUIET_WATCH)
    with open(LOG_A, "rb") as f:
        f.seek(start)
        text = f.read().decode("utf-8", "replace")
    loads = text.count("hello sent (our game loaded)")
    calls = Counter(re.findall(r"Internal game exception thrown in REMethodDefinition::invoke for (\S+)", text))
    known = len(re.findall(r"invoke for via\.GameObject\.get_Transform\s*\n[^\n]*Exception name[^\n]*\n[^\n]*friend's weapon was "
                           r"taken away by a load", text))
    if known:
        calls["via.GameObject.get_Transform"] -= min(known, 1)
        calls = +calls                                   # drop zero counts
    ok = loads >= 1 and not calls
    print(("PASS" if ok else "FAIL") + ": A's load (%d 'our game loaded'): %d engine exception(s)%s (want 1+, 0) | %s" % (
        loads, sum(calls.values()), (": " + ", ".join("%s x%d" % kv for kv in calls.most_common(5))) if calls else "", loaded[-80:]))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
