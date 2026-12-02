"""t_ghost_load_place.py (dev test, two bots): the friend's body is not placed while a load runs.

The body goes with a load, and calls on it then throw (2026-11-30, 2026-12-01): the aim bend, the pose and our own
character's parts wait while "in play" says no or a scene transition runs. Placing the body before the late update
(2026-12-02) came without that check (review 2026-12-02).

    python -I t_ghost_load_place.py       (bot A, with the friend's body ready there, loads slot 3 in third person)

PASS: in the frames of A's load that those callbacks skip, with the body still there ("ready"), it was never placed
(snip/t_ghost_load_place.lua). A load with no such frame proves nothing (SKIP).
"""
import os
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402


def main():
    ok, st = v8bots.lua("A", "return coop8_ghost_body_state and coop8_ghost_body_state().state or 'none'")
    if st.strip() != "ready":
        print("SKIP: no friend's body ready in A (%s)" % st.strip())
        return 0
    with open(os.path.join(HERE, "snip", "t_ghost_load_place.lua"), encoding="utf-8") as f:
        ok, text = v8bots.lua("A", f.read(), 20)
    if not text.startswith("running"):
        print("FAIL: the snip didn't start: " + text.strip())
        return 1
    r = subprocess.run([sys.executable, "-I", os.path.join(HERE, "load_slot.py"), "A", "3", "tps"], capture_output=True, text=True,
                       timeout=300)
    loaded = (r.stdout.strip().splitlines() or ["?"])[-1]
    time.sleep(3)
    ok, counts = v8bots.lua("A", "local m = TGLP TGLP = nil if not m then return '-' end "
                                 "return string.format('%d %d %d %d', m.frames, m.skipped, m.ready, m.placed)")
    try:
        frames, skipped, ready, placed = (int(x) for x in counts.split())
    except ValueError:
        print("FAIL: no counts from A (%s) | %s" % (counts.strip(), loaded[-80:]))
        return 1
    verdict = "FAIL" if placed else ("PASS" if ready else "SKIP")
    print("%s: A's load: %d frames, %d skipped by the body's other callbacks, %d of them with the body still there: placed in %d "
          "(want 0) | %s" % (verdict, frames, skipped, ready, placed, loaded[-80:]))
    return 1 if placed else 0


if __name__ == "__main__":
    sys.exit(main())
