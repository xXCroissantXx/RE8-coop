"""ch10_pair.py (dev only): both bots at the start of a chapter of Shadows of Rose, linked, scenes skipped, still and unhurt.
    python -I ch10_pair.py Chapter10_1 [x y z]"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
import ch10_start as cs  # noqa: E402
from hwlib import lua, snip  # noqa: E402

QUIET = "BOT_WALK = BOT_WALK or {} BOT_WALK.on, BOT_WALK.follow2, BOT_FOLLOW = false, false, false return B.god_on()"
SCENE = "local e = coop8_event_running(os.clock()) if e then coop8_skip_scene('bot') end return tostring(e)"


def quiet_scenes(tries=25):
    for _ in range(tries):
        if [lua(c, SCENE) for c in "AB"] == ["false", "false"]:
            return True
        time.sleep(1.5)
    return False


def pair(ch, spot=None):
    for c in "AB":
        if not cs.start(c, ch):
            return False
    for c in "AB":
        lua(c, QUIET)
    quiet_scenes()
    end = time.time() + 60
    while time.time() < end and sorted(lua(c, "return tostring(coop8_join_role())") for c in "AB") != ["guest", "host"]:
        time.sleep(1)
    if spot:
        for i, c in enumerate("AB"):
            lua(c, "return B.warp(%f, %f, %f)" % (spot[0] + i, spot[1], spot[2] + i))
        time.sleep(4)
    return True


if __name__ == "__main__":
    a = sys.argv[1:]
    print("ok", pair(a[0], [float(v) for v in a[1:4]] or None))
