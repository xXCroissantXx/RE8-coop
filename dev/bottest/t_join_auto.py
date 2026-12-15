"""t_join_auto.py (dev test, v0.5.3): a session joined from the main menu while its host plays starts the guest's game
at once (owner 2026-11-30: "when someone joins a session in the co op menu the session is currently progressing they
should join in automatically not have to press continue"). Bot A is the guest, at the main menu (title_only.py A);
the session is faked (coop8_session_fake) and the join is noted the way the session list's line does it
(coop8_lobby_note_join: the lobby and the host's chapter as the list showed it), with no Steam call. Bot B plays.

    python -I t_join_auto.py

1. a join while the host is at the menu (chapter "-"): A stays at the main menu and says nothing starts;
2. a join while the host plays ("Chapter 2-1"): A loads its own latest save through the menu's Continue at once and
   gets into the game, the joiner.
Prints PASS / FAIL lines and "TJA n/m".
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import start_pair as sp  # noqa: E402
import v8bots  # noqa: E402


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return str(r).strip()


FAKE = ('coop8_session_fake = { state = "%s", type = "public", lobby = "109775241000000001", owner = "2", '
        'owner_name = "Bot B", peer = "2", peer_name = "Bot B", members = 2, error = "-" } return "fake %s"')
PLAY = 'return tostring(coop8_in_play and coop8_in_play()) .. "|" .. tostring(coop8_join_forced and coop8_join_forced())'
FSCREEN = ('local stm = sdk.get_managed_singleton("app.SceneTransitionManager") '
           'if coop8_in_play and coop8_in_play() then return "play" end '
           'if stm:call("get_isRunningTransition") and stm:get_field("MainLoopNo") == 12 then return "fscreen" end '
           'return "menu or loading"')


def main():
    rows = []
    lua("A", "coop8_join_world = 'own' return 1")      # (the host's world instead: t_hostworld_menu.py)

    def check(name, ok, detail):
        rows.append(ok)
        print(("PASS " if ok else "FAIL ") + name + ": " + detail, flush=True)

    log = os.path.join(sp.COPIES["A"]["dir"], "re2_framework_log.txt")

    def lines_since(n):
        return [l for i, l in enumerate(open(log, encoding="utf-8", errors="replace")) if i >= n]

    if "menu" not in lua("A", FSCREEN):
        print("A isn't at the main menu (title_only.py A)"); return 1
    # 1. the host at the menu: nothing starts
    start = sum(1 for _ in open(log, encoding="utf-8", errors="replace"))
    print(lua("A", FAKE % ("none", "none")))
    time.sleep(1.5)
    print(lua("A", 'coop8_lobby_note_join("109775241000000001", "-") return "join noted (host at the menu)"'))
    print(lua("A", FAKE % ("joined", "joined")))
    time.sleep(6.0)
    st = lua("A", FSCREEN)
    waits = [l for l in lines_since(start) if "our game waits (the host is at the menu)" in l]
    check("a join while the host is at the menu: A stays at the menu", st.startswith("menu") and len(waits) == 1,
          f"{st}; 'waits' lines {len(waits)}")
    # 2. the host plays: A starts its own latest save at once
    start = sum(1 for _ in open(log, encoding="utf-8", errors="replace"))
    print(lua("A", FAKE % ("none", "none")))
    time.sleep(1.5)
    print(lua("A", 'coop8_lobby_note_join("109775241000000001", "Chapter 2-1") return "join noted (host playing)"'))
    print(lua("A", FAKE % ("joined", "joined")))
    t0 = time.time()
    st = ""
    while time.time() - t0 < 40:
        time.sleep(2)
        st = lua("A", FSCREEN)
        if st.startswith("fscreen") or st.startswith("play"):
            break
    got = lines_since(start)
    starting = [l for l in got if "the host is playing (Chapter 2-1): starting our game" in l]
    loading = [l for l in got if "guest: loading our latest save" in l]
    check("a join while the host plays: A loads its own latest save", (st.startswith("fscreen") or st.startswith("play"))
          and len(starting) == 1 and len(loading) == 1, f"after {time.time() - t0:.0f} s: {st}; start lines {len(starting)}, load lines {len(loading)}")
    lua("A", open(os.path.join(HERE, "snip", "nk_confirm.lua"), encoding="utf-8").read(), 15)     # (no keys) F
    t1 = time.time()
    while time.time() - t1 < 60:
        time.sleep(2)
        st = lua("A", PLAY)
        if st.startswith("true"):
            break
    check("A is in play, the joiner", st == "true|joiner", st)
    print(lua("A", 'coop8_session_fake = nil return "fake off"'))
    print(f"TJA {sum(rows)}/{len(rows)}")
    return 0 if all(rows) else 1


if __name__ == "__main__":
    try:
        code = main()
    finally:                       # the fake session never stays behind (it forces the joiner role)
        lua("A", 'coop8_session_fake = nil return "fake off"')
    sys.exit(code)
