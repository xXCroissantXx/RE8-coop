"""t_lobby_guest.py (dev test, plan Task 8): the guest starts with the session's host. Bot A is the guest (a session
"joined" through coop8_session_fake, at the main menu), bot B sends the host's "lobbystart" over the test link.

    python -I t_lobby_guest.py

1. a start sent while A isn't in the session yet, then A joins: A doesn't start (RF5: never one from before joining);
2. a start after joining: A loads its own latest save and gets into the game within 40 s, forced "joiner";
3. a start while A is in play: A stays in play and says so once (RF5); A keeps its own view mode.
No keys are sent. Prints PASS / FAIL lines and "TLG n/m".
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
        'owner_name = "Bot B", peer = "2", members = 2, error = "-" } return "fake %s"')
PLAY = 'return tostring(coop8_in_play and coop8_in_play()) .. "|" .. tostring(coop8_join_forced and coop8_join_forced())'
FSCREEN = ('local stm = sdk.get_managed_singleton("app.SceneTransitionManager") '
           'if coop8_in_play and coop8_in_play() then return "play" end '
           'if stm:call("get_isRunningTransition") and stm:get_field("MainLoopNo") == 12 then return "fscreen" end '
           'return "menu or loading"')


def main():
    rows = []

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
    print(lua("A", 'local g = sdk.get_managed_singleton("app.GameRecordManager") g:call("setTPSMode", true) return "remembered: third person"'))
    print(lua("B", 'coop8_send_event("lobbystart continue - " .. "' + run + '2") return "start sent"'))
    t0 = time.time()
    st = ""
    while time.time() - t0 < 40:                 # its own save loads: the "press F" screen (a player presses F) or play
        time.sleep(2)
        st = lua("A", FSCREEN)
        if st.startswith("fscreen") or st.startswith("play"):
            break
    check("the host's start: A loads its own save", st.startswith("fscreen") or st.startswith("play"), f"after {time.time() - t0:.0f} s: {st}")
    lua("A", open(os.path.join(HERE, "snip", "nk_confirm.lua"), encoding="utf-8").read(), 15)     # (no keys) F
    t1 = time.time()
    while time.time() - t1 < 60:
        time.sleep(2)
        st = lua("A", PLAY)
        if st.startswith("true"):
            break
    check("A is the joiner", st.endswith("joiner"), st)
    tps = lua("A", 'local m = sdk.find_type_definition("app.UtilApp"):get_method("isTPSGameMode") return tostring(m:call(nil))')
    check("A plays in its own (third person) view", tps == "true", "isTPSGameMode=" + tps)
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
    sys.exit(main())
