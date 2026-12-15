"""t_lobby_guest.py (dev test, plan Task 8): the guest starts with the session's host. Bot A is the guest (a session
"joined" through coop8_session_fake, at the main menu), bot B sends the host's "lobbystart" over the test link.

    python -I t_lobby_guest.py            (plain: the start with nothing open over the main menu;
                                           fps: A's remembered view is first person;
                                           coop: the start arrives while A shows the Co-op page;
                                           bonus: while A has Bonuses open (closed by a right click);
                                           own: while A has the game's own "Load most recent saved data?" box
                                           open, and the player answers Yes (a real click): A starts once, on
                                           its own, the host's start not run on top of it, review 2026-11-30)

1. a start sent while A isn't in the session yet, then A joins: A doesn't start (RF5: never one from before joining);
2. a start after joining, while A has the game's Options open (not with plain): A waits at the menu 12 s (review
   2026-11-29), then, Options closed with a right click (the only input sent, to A's window), loads its own latest
   save through the menu's own Continue and gets into the game within 40 s, forced "joiner";
3. a start while A is in play: A stays in play and says so once (RF5); A keeps its own view mode, and its
   screen is drawn (2026-11-29: the old load came in first person on a black screen).
Prints PASS / FAIL lines and "TLG n/m".
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import start_pair as sp  # noqa: E402
import v8bots  # noqa: E402
import botkeys  # noqa: E402
import winshot  # noqa: E402


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return str(r).strip()


FAKE = ('coop8_session_fake = { state = "%s", type = "public", lobby = "109775241000000001", owner = "2", '
        'owner_name = "Bot B", peer = "2", members = 2, error = "-" } return "fake %s"')
PLAY = 'return tostring(coop8_in_play and coop8_in_play()) .. "|" .. tostring(coop8_join_forced and coop8_join_forced())'
OPEN_SCREEN = ('local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene") '
               'local m = sc:call("findGameObject(System.String)", "GUIMainMenu"):call("getComponent(System.Type)", sdk.typeof("app.GUIMainMenu")) '
               'coop8_gamemenu_data.main.bypass = true local ok = pcall(m.call, m, "%s") coop8_gamemenu_data.main.bypass = false '
               'return "%s opened: " .. tostring(ok)')
OPEN_OPTIONS = OPEN_SCREEN % ("onOption", "Options")
FSCREEN = ('local stm = sdk.get_managed_singleton("app.SceneTransitionManager") '
           'if coop8_in_play and coop8_in_play() then return "play" end '
           'if stm:call("get_isRunningTransition") and stm:get_field("MainLoopNo") == 12 then return "fscreen" end '
           'return "menu or loading"')


def main(plain=False, fps=False, coop=False, bonus=False, own=False):
    rows = []
    lua("A", "coop8_join_world = 'own' return 1")      # (the host's world instead: t_hostworld_menu.py)

    def check(name, ok, detail):
        rows.append(ok)
        print(("PASS " if ok else "FAIL ") + name + ": " + detail, flush=True)

    run = str(int(time.time()))                     # stamps unique to this run (a start's stamp is handled once)
    log = os.path.join(sp.COPIES["A"]["dir"], "re2_framework_log.txt")
    start = sum(1 for _ in open(log, encoding="utf-8", errors="replace"))
    print(lua("A", FAKE % ("none", "none")))
    time.sleep(1.0)
    print(lua("B", 'coop8_send_event("lobbystart continue - " .. "' + run + '1") return "old start sent"'))
    time.sleep(2.0)
    print(lua("A", FAKE % ("joined", "joined")))
    time.sleep(3.0)
    st = lua("A", PLAY)
    check("a start from before joining is ignored", st.startswith("false"), "in play|forced = " + st)
    # the guest keeps its own first / third person: its remembered choice set to third person here
    print(lua("A", 'local g = sdk.get_managed_singleton("app.GameRecordManager") g:call("setTPSMode", %s) return "remembered: %s person"'
              % (("false", "first") if fps else ("true", "third"))))
    # the start arrives while A has the game's Options screen open over the main menu (review 2026-11-29): A waits,
    # and follows once Options is closed (a right click, the game's own Back there)
    if coop:            # where a guest usually is when the host starts: on the Co-op page it joined from
        print(lua("A", 'return "Co-op page open: " .. tostring(coop8_gamemenu_open("main", coop8_lobby_root_page()))'))
        time.sleep(2.0)
    elif bonus:
        print(lua("A", OPEN_SCREEN % ("onBonusMenu", "Bonuses")))
        time.sleep(2.0)
    elif own:
        print(lua("A", OPEN_SCREEN % ("onContinue", "Continue's question box")))
        time.sleep(2.0)
    elif not plain:
        print(lua("A", OPEN_OPTIONS))
        time.sleep(2.0)
    print(lua("B", 'coop8_send_event("lobbystart continue - " .. "' + run + '2") return "start sent"'))
    if not plain and not coop:
        # 12 s with the screen open: the game's screen list reads as nothing for a frame every second or two (bots
        # 2026-11-29), which must not count as it closing
        what = "Bonuses" if bonus else ("Continue's question box" if own else "Options")
        time.sleep(12.0)
        st = lua("A", FSCREEN)
        lines = [l for i, l in enumerate(open(log, encoding="utf-8", errors="replace")) if i >= start]
        waiting = [l for l in lines if "waiting for it to close" in l]
        closed = [l for l in lines if "closed: following" in l]
        check(f"a start with {what} open: A waits at the menu", st.startswith("menu") and len(waiting) == 1 and not closed,
              f"{st}; waiting lines {len(waiting)}; 'closed' lines {len(closed)}")
        if own:
            botkeys.send("A", "seq", ["click:0.5:0.555", "wait:1"])      # the box's Yes: the player's own start
        else:
            botkeys.send("A", "rclick", ["0.5", "0.3"])
    t0 = time.time()
    st = ""
    while time.time() - t0 < 40:                 # its own save loads: the "press F" screen (a player presses F) or play
        time.sleep(2)
        st = lua("A", FSCREEN)
        if st.startswith("fscreen") or st.startswith("play"):
            break
    check("the host's start: A loads its own save", st.startswith("fscreen") or st.startswith("play"), f"after {time.time() - t0:.0f} s: {st}")
    if st.startswith("fscreen"):
        # a player who takes a while on the "press F" screen: no "Couldn't load your save" (review 2026-11-29)
        time.sleep(25)
        st = lua("A", FSCREEN)
        nolo = [l for i, l in enumerate(open(log, encoding="utf-8", errors="replace")) if i >= start and "Couldn't load" in l]
        check("25 s on the 'press F' screen: still waiting, no 'Couldn't load'", st.startswith("fscreen") and not nolo,
              f"{st}; messages {len(nolo)}")
    lua("A", open(os.path.join(HERE, "snip", "nk_confirm.lua"), encoding="utf-8").read(), 15)     # (no keys) F
    t1 = time.time()
    while time.time() - t1 < 60:
        time.sleep(2)
        st = lua("A", PLAY)
        if st.startswith("true"):
            break
    check("A is in play, the joiner", st == "true|joiner", st)
    if own:
        lines = [l for i, l in enumerate(open(log, encoding="utf-8", errors="replace")) if i >= start]
        own_l = [l for l in lines if "started on their own" in l]
        ours = [l for l in lines if "guest: loading our latest save" in l or "closed: following" in l]
        check("the player's own start: the host's start isn't run on top of it", len(own_l) >= 1 and not ours,
              f"'on their own' lines {len(own_l)}, our start's lines {len(ours)}")
    tps = lua("A", 'local m = sdk.find_type_definition("app.UtilApp"):get_method("isTPSGameMode") return tostring(m:call(nil))')
    want = "false" if fps else "true"
    check(f"A plays in its own ({'first' if fps else 'third'} person) view", tps == want, "isTPSGameMode=" + tps)
    # and its screen is drawn: the old load put a third person player on a black screen (bots 2026-11-29)
    lt = None
    for _ in range(10):
        lt = winshot.light("A")
        if lt and lt[0] > 40:
            break
        time.sleep(1)
    check("A's screen is drawn (not black)", bool(lt) and lt[0] > 40, f"brightest {lt and lt[0]}, lit {lt and round(lt[1] * 100, 1)}%")
    time.sleep(8)
    print(lua("B", 'coop8_send_event("lobbystart continue - " .. "' + run + '3") return "start sent in play"'))
    time.sleep(4)
    st = lua("A", PLAY)
    lines = [l for i, l in enumerate(open(log, encoding="utf-8", errors="replace")) if i >= start and "already playing" in l and "[coop8_lobby]" in l]
    check("a start in play: stays in play, says so once", st.startswith("true") and len(lines) == 1, f"{st}; messages {len(lines)}")
    lua("A", 'coop8_session_fake = nil return 1')
    print(f"TLG {sum(rows)}/{len(rows)}")
    return 0 if all(rows) else 1


if __name__ == "__main__":
    a = sys.argv[1:]
    sys.exit(main(plain="plain" in a, fps="fps" in a, coop="coop" in a, bonus="bonus" in a, own="own" in a))
