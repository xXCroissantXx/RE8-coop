"""t_rose_place.py (dev only): one bot copy goes from Rose's story straight to its own save, and stands where the save says.

    python -I t_rose_place.py [A|B]        (the copy is at the main menu or in play; slot 3 is loaded, nothing is saved)

Rose's chapter start leaves the game's start-place marker set (app.PlayerUtility.InitialPositionMarker): the next load took it
over the save's place and stood the player at Rose's start (bots 2026-12-22).
"""
import re
import time
import sys
import os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import v8bots  # noqa: E402
import load_slot  # noqa: E402
import ch10_start  # noqa: E402

C = sys.argv[1] if len(sys.argv) > 1 else "A"
MARK = "local m = sdk.find_type_definition('app.PlayerUtility'):get_field('initialPositionMarker'):get_data(nil) return tostring(m and m:get_field('IsSet'))"
bad = 0


def place():
    r = v8bots.lua(C, "local p = sdk.get_managed_singleton('app.PropsManager'):get_field('<Player>k__BackingField') local q = p:call('get_Transform'):call('get_Position') return string.format('AT %s %.2f %.2f %.2f', p:call('get_Name'), q.x, q.y, q.z)")[1]
    m = re.search(r"AT (\S+) (\S+) (\S+) (\S+)", r)
    return m[1], tuple(float(m[i]) for i in (2, 3, 4))


def check(ok, what, more=""):
    global bad
    bad += 0 if ok else 1
    print("PASS" if ok else "FAIL", what, "|", more)


load_slot.main(C, 3)
load_slot.main(C, 3)                       # twice: the first one uses up a marker left from before
who, want = place()
print("the save's place", who, want)
print(ch10_start.start(C, "Chapter10_3"))
end = time.time() + 25
while time.time() < end and "true" in v8bots.lua(C, MARK)[1]:
    time.sleep(0.5)
check("false" in v8bots.lua(C, MARK)[1], "the start marker is let go once she is in play (or the first Restart starts her chapter over)")
load_slot.main(C, 3)
who, got = place()
off = sum((a - b) ** 2 for a, b in zip(want, got)) ** 0.5
check(who == "pl1000" and off < 1.0, "from Rose's story, the save's own place", f"{who} {got}, {off:.2f} m off")
print("TRP ==", "PASS" if not bad else "FAIL")
sys.exit(1 if bad else 0)
