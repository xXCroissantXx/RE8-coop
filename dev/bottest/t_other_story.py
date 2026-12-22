"""t_other_story.py (dev test, two games): the guest is in play in one story, the host in the other; the guest takes the host's world
("Load the host's world"): its game goes to the main menu, starts the host's story and stands in their world. Nothing is saved (the bots' save guard).
    python -I t_other_story.py rose | main          whose story the host plays"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import *  # noqa: F401,F403
import ch10_start as C, subprocess
FAKE = ('coop8_session_fake = { state = "%s", type = "public", lobby = "109775241000000001", owner = "%s", '
        'owner_name = "%s", peer = "%s", members = 2, chapter = "%s", error = "-" } return "fake %s"')
DIFF = "return tostring(sdk.get_managed_singleton('app.Ch10GameRecordManager'):call('getDifficulty', false))"
NOW = "return ((fs.read('coop8_coopsave_now.txt') or '?'):gsub('%s+$', ''))"
AT = "return tostring(coop8_current_chapter())"
bad = []


def check(name, ok, got=""):
    print("PASS" if ok else "FAIL", name, "|", str(got)[:260], flush=True)
    if not ok:
        bad.append(name)


for c in "AB":
    lua(c, "coop8_session_fake = nil return 1")
rose = sys.argv[1] == "rose"
r_, m_ = ("A", "B") if rose else ("B", "A")
if "stay" not in sys.argv:
    subprocess.run([sys.executable, "-I", "load_slot.py", m_, "3"], capture_output=True, timeout=200)
    C.start(r_, "Chapter10_3")
    time.sleep(8)
lua("A", "coop8_join_force('host') coop8_join_on_hello(0) return 1"); lua("B", "coop8_join_force('joiner') coop8_join_on_hello(0) return 1")      # (as a session does)
time.sleep(3)
CHAP = lua("A", "return coop8_chapter_label(coop8_current_chapter())").strip()
lua("A", FAKE % ("hosting", "2", "Bot A", "1", "-", "hosting"))
lua("B", FAKE % ("joined", "2", "Bot A", "2", CHAP, "joined"))
print("A", lua("A", C.WHERE), CHAP); print("B", lua("B", C.WHERE), flush=True)
if not bad:
    print("asked:", lua("B", "return tostring(coop8_hostworld_load_now('A'))"))          # (the menu's "Yes, load it")
    time.sleep(3)
    end, w = time.time() + 170, None
    want = "Chapter10_3 play=true pl3000" if rose else "Chapter2_1 play=true pl"
    while time.time() < end:
        lua("B", snip("nk_confirm.lua"))
        w = lua("B", C.WHERE)
        if want in w and ("DLC05_2/" in w) == rose:
            break
        time.sleep(2)
    check("the guest plays the host's story", want in w and ("DLC05_2/" in w) == rose, w)
    time.sleep(6)
    a, b = lua("A", C.WHERE).split(), lua("B", C.WHERE).split()
    check("the same chapter, near the host", a[1] == b[1] and sum((float(x) - float(y)) ** 2 for x, y in zip(a[-3:], b[-3:])) < 25, (a, b))
    check("in the host's world", "true" in lua("B", "return tostring(coop8_hostworld.borrowed)"))
    print("logs:", *[l[13:200] for l in open(r"C:\RE8-coop-test\re2_framework_log.txt", encoding="utf-8", errors="replace").read().splitlines() if "coop8_hostworld]" in l or "coop8_lobby]" in l or "coop8_rose]" in l][-14:], sep="\n   ")
print("TOS", sys.argv[1], "== PASS" if not bad else "bad: " + "; ".join(bad))
