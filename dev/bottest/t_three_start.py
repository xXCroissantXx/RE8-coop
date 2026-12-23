"""t_three_start.py (dev test, three games at the main menu: bash three_menu.sh first; 2026-12-22): the story started by three from the
co-op lobby. A hosts, B and C are Ready guests (sessions made up, no Steam call; the links are the local test ones).
A continues its save: B and C each get A's world, in play next to A; everybody sees two friends, each with a body; the saves unchanged.
    python -I t_three_start.py"""
import os, subprocess, sys, time
os.environ["COOP8_THREE"] = "1"
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hwlib import *  # noqa: E402,F401,F403
from t_boss import saves as savehash  # noqa: E402
FOUR = bool(os.environ.get("COOP8_FOUR"))              # (four games at the menu: COOP8_FOUR=1 bash three_menu.sh)
P, GUESTS = ("ABCD", "BCD") if FOUR else ("ABC", "BC")
LOG = {"A": r"C:\RE8-coop-test2\re2_framework_log.txt", "B": r"C:\RE8-coop-test\re2_framework_log.txt", "C": r"C:\RE8-coop-test3\re2_framework_log.txt", "D": r"C:\RE8-coop-test4\re2_framework_log.txt"}
FAKE = ('coop8_session_fake = { state = "%%s", type = "public", lobby = "109775241000000001", owner = "1", owner_name = "Bot A", '
        'peer = "%%s", members = %d, chapter = "%%s", error = "-" } return 1' % len(P))
FRIEND = """local s = coop8_friend_pos(os.clock(), %d)
if not s then return 'none' end
local was = coop8_use(%d) local b = coop8_ghost_body and coop8_ghost_body() coop8_use(was)
return string.format('%%.2f %%.2f %%.2f %%s', s.px, s.py, s.pz, tostring(b ~= nil))"""
WHO = {c: P.replace(c, "") for c in P}            # each game's friends, in order
before = savehash()
for c in P:
    lua(c, "coop8_session_fake = nil BOT_WALK = BOT_WALK or {} BOT_WALK.on, BOT_WALK.follow2, BOT_FOLLOW = false, false, false return 1")
time.sleep(1)
lua("A", FAKE % ("hosting", "2", "-"))
for c in GUESTS:
    lua(c, FAKE % ("joined", "1", "-"))
time.sleep(3)
for c in GUESTS:
    lua(c, "coop8_lobby_set_ready(true) return 1")
time.sleep(1)
check("every guest is Ready", all(lua(c, "return tostring(coop8_lobby_ready())") == "true" for c in GUESTS))
n = {c: info(c).get("swaps") for c in GUESTS}
print(subprocess.run([sys.executable, "-I", "load_slot.py", "A", "3"], capture_output=True, text=True).stdout.strip()[-150:])
t = time.time()
for c in GUESTS:
    check(f"{c} comes along", into_play(c, 170, n[c] + 1), f"{time.time() - t:.0f} s")
for _ in range(40):                              # their joins over
    if all(lua(c, "return tostring(coop8_join_role())") == "guest" for c in GUESTS):
        break
    time.sleep(1)
time.sleep(6)
i = {c: info(c) for c in P}
for c in GUESTS:
    d = sum((i[c][k] - i["A"][k]) ** 2 for k in "xyz") ** .5
    check(f"{c} is in the host's world, next to the host", i[c]["borrowed"] is True and i[c]["chapter"] == i["A"]["chapter"] and d < 8, (i[c]["borrowed"], i[c]["chapter"], round(d, 1)))
check("the host stays in their own world", not i["A"]["borrowed"] and lua("A", "return tostring(coop8_join_role())") != "guest", i["A"]["role"])
for c, fr in WHO.items():
    for k, w in enumerate(fr, 1):
        g = lua(c, FRIEND % (k, k)).split()
        ok = len(g) == 4 and g[3] == "true" and all(abs(float(g[j]) - i[w]["xyz"[j]]) < 1.0 for j in range(3))
        check(f"{c} sees {w}, with a body", ok, " ".join(g) + f" want {i[w]['x']:.2f} {i[w]['y']:.2f} {i[w]['z']:.2f}")
for c in P:
    errs = [x for x in open(LOG[c], encoding="utf-8", errors="replace").read().splitlines() if "coop8_" in x and (" error: " in x or "attempt to" in x)]
    check(f"no script errors in {c}", not errs, errs[-1][-200:] if errs else "")
check("saves unchanged", savehash() == before)
print(f"T3S {sum(ROWS)}/{len(ROWS)}")
