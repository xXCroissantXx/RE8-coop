"""start_nokeys.py (dev only): start ONE bot copy and get it into the game with no key presses at all.

    python -I start_nokeys.py B            latest save, as the save was (first or third person)
    python -I start_nokeys.py B --fps      first person   (--tps: third person, see the note)
    python -I start_nokeys.py A --slot=1   save slot 1 instead of the latest

Title -> main menu by code (GUITitle.onMainMenu), then snip/load_nokeys.lua: the latest save is loaded with
SaveLoadHelper.StartLoadAuto + requestLoadGameJump (no "Load saved data?" dialog) and the "press F" screen is
passed by answering the game's own confirm input for that screen only. Then the bot helpers are loaded.
Note: --tps was not honoured by this path on 2026-11-29 (the copy came up in first person); rejoin.py --tps (keys,
idle-gated) gives third person.
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import start_pair as sp  # noqa: E402
import title_only  # noqa: E402


def main(c, mode, slot=None):
    if title_only.main(c) != 0:
        return 1
    pre = {"fps": "LOAD_TPS = false", "tps": "LOAD_TPS = true"}.get(mode, "LOAD_TPS = nil")
    pre += " LOAD_SLOT = " + (str(int(slot)) if slot is not None else "nil")
    sp.v8bots.lua(c, pre + " return 1")
    ok, r = sp.v8bots.lua(c, open(os.path.join(HERE, "snip", "load_nokeys.lua"), encoding="utf-8").read(), 20)
    sp.log(f"{c}: load_nokeys: {ok} {r}")
    path = os.path.join(sp.v8bots.COPIES[c], "reframework", "data", "coop8_load.txt")
    end = time.time() + 300
    txt = ""
    while time.time() < end:
        try:
            txt = open(path, encoding="utf-8", errors="replace").read()
        except OSError:
            txt = ""
        if "phase=done" in txt:
            break
        time.sleep(2)
    sp.log(f"{c}: " + txt.strip().replace("\n", " | "))
    time.sleep(3)
    files = ["bot_prelude.lua"] + ([os.path.join("snip", f) for f in ("bot_walk.lua", "bot_ladder.lua", "bot_fight.lua")] if c == "B" else [])
    for f in files:
        sp.log(f"{c}: {f}: {sp.v8bots.lua(c, open(os.path.join(HERE, f), encoding='utf-8').read(), 30)}")
    sp.log(f"{c}: {sp.v8bots.lua(c, 'return B.god_on() .. \" \" .. B.state()')}")
    return 0 if "in the game" in txt else 1


if __name__ == "__main__":
    a = [x for x in sys.argv[1:] if not x.startswith("--")]
    m = "fps" if "--fps" in sys.argv else "tps" if "--tps" in sys.argv else None
    sl = next((x.split("=", 1)[1] for x in sys.argv if x.startswith("--slot=")), None)
    sys.exit(main(a[0] if a else "B", m, sl))
