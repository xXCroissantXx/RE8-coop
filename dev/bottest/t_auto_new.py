"""t_auto_new.py (dev test, owner 2026-12-20: "automatic new game starts with the host's selected difficulty and POV"): a host's
New Game takes the guest in at once. Bot B hosts (coop8_session_fake "hosting"), bot A is the guest ("joined").

1. both at the main menu: B starts a new game through the game's own menu (New Game, the difficulty decided). B sends
   "lobbystart new d<difficulty>v<t|f>"; A starts the game's new game at once, no question or difficulty screen, and is
   in play on B's difficulty and view; A's checkpoints are a co-op world's with no co-op save (C.coop, no slot);
   (the co-op lobby, 2026-12-21: A picks Ready first; B's start says "not anyway", 0, and a guest not ready wouldn't follow)
2. A in play: a host's new game on Hardcore in first person arrives, "Start anyway" (a guest in play is never ready): A goes
   to the main menu and starts it; in play on Hardcore, first person;
3. the saves are unchanged.
Prints PASS / FAIL lines and "TAN n/m".
    python -I t_auto_new.py"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import ch_start  # noqa: E402
import start_pair as sp  # noqa: E402
import v8bots  # noqa: E402
from t_boss import saves  # noqa: E402
from hwlib import into_play  # noqa: E402

results = []


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return str(r).strip()


def check(name, ok, info=""):
    results.append(ok)
    print(("PASS " if ok else "FAIL ") + name + (": " + str(info) if info != "" else ""), flush=True)


FAKE = ('coop8_session_fake = { state = "%s", type = "public", lobby = "109775241000000001", owner = "%s", '
        'owner_name = "%s", peer = "%s", members = 2, error = "-" } return "fake %s"')
STATE = ("local g = sdk.get_managed_singleton('app.GameRecordManager') local now = (fs.read('coop8_coopsave_now.txt') or '?'):gsub('%s+$', '') "
         "return tostring(coop8_in_play() == true) .. '|' .. tostring(g:call('getDifficulty', false)) .. '|' .. "
         "tostring(sdk.find_type_definition('app.UtilApp'):get_method('isTPSGameMode'):call(nil)) .. '|' .. now")
HARD, CASUAL = 4054003385, 2081395632
# The menu's decide called by script (not through the difficulty screen's own input) leaves that screen in the game's
# input list for good (bots 2026-12-20: still there in play, the player's input blocked): taken out as the stuck save
# screen was (memory: leaveExclusive, then hidden). A player's own decide closes it.
UNSTICK = ("local gm = sdk.get_managed_singleton('app.GUIManager') local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), "
           "sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene') local go = sc:call('findGameObject(System.String)', 'GUIDifficulty') "
           "local d = go and go:call('getComponent(System.Type)', sdk.typeof('app.GUIDifficulty')) local n = 0 "
           "if d then for i = 1, 3 do if pcall(gm.call, gm, 'leaveExclusive(app.IGUIDriver)', d) then n = n + 1 end end go:call('set_DrawSelf', false) end "
           "return 'difficulty screen taken out: ' .. n")


def wait_play(c, secs):
    return into_play(c, secs)


def main():
    before = saves()
    for c in "AB":
        lua(c, "coop8_session_fake = nil return 1")
    print(lua("A", UNSTICK), lua("B", UNSTICK))
    print("menus:", ch_start.menu("A"), ch_start.menu("B"), flush=True)
    time.sleep(3)
    print(lua("B", FAKE % ("hosting", "2", "Bot B", "1", "hosting")))
    print(lua("A", FAKE % ("joined", "2", "Bot B", "2", "joined")))
    lua("B", "if not TAN_WRAPPED then TAN_WRAPPED = true local o = coop8_send_event coop8_send_event = function(t, ...) if tostring(t):find('^lobbystart') then TAN_ALL = (TAN_ALL or '') .. t .. ';' TAN_SENT = TAN_SENT or t end return o(t, ...) end end TAN_SENT, TAN_ALL = nil, nil return 1")
    time.sleep(3)
    # (after joining: Ready is reset on the join itself)
    print(lua("A", "coop8_lobby_set_ready(true) return 'A ready: ' .. tostring(coop8_lobby_ready())"))
    # 1. B's own New Game from its menu
    print("B:", sp.gui_call("B", "app.GUIMainMenu", "onNewGame"), flush=True)
    time.sleep(3)
    # The difficulty screen's own decide writes the difficulty (GameRecordManager, current and volatile) BEFORE the
    # menu's onDecideDifficulty: real keys on bot B, 2026-12-21, Hardcore picked -> "lobbystart new d4054003385vt".
    # The menu's handler called by script skips that write (a fresh game then sent "lobbystart new -" and no guest
    # followed: this test's 3/10). The pick is made here as the screen makes it; setDifficulty(d, false) gives the same
    # two values (bot A).
    print("B:", lua("B", f"sdk.get_managed_singleton('app.GameRecordManager'):call('setDifficulty', {CASUAL}, false) return 'picked Casual'"), flush=True)
    print("B:", sp.gui_call("B", "app.GUIMainMenu", "onDecideDifficulty"), flush=True)
    time.sleep(1)
    print("B:", lua("B", UNSTICK))
    sent = lua("B", "return tostring(TAN_SENT)")
    check("the host's start carries its difficulty and view", sent.startswith("lobbystart new d") and (sent.split()[2].endswith("vt") or sent.split()[2].endswith("vf")), sent)
    check("everyone ready: not an 'anyway' start", sent.endswith(" 0"), sent)
    lines = lua("B", "return tostring(TAN_ALL)")
    check("and the line v0.5.19 knows after it", lines == sent + ";" + sent[:-2] + ";", lines)
    time.sleep(4)
    drawn = sp.gui_list("A")
    # started: no difficulty screen, and the main menu gone (loading, the opening movie, or in play)
    check("the guest started at once (no question, no difficulty screen)", "GUIDifficulty" not in drawn and "GUIMainMenu" not in drawn,
          drawn.replace("\n", " ")[:200])
    okA, okB = wait_play("A", 180), wait_play("B", 180)
    check("both in play", okA and okB, (okA, okB))
    time.sleep(5)
    a, b = lua("A", STATE).split("|"), lua("B", STATE).split("|")
    check("the guest's difficulty is the host's pick (Casual)", a[1] == b[1] == str(CASUAL) and sent.split()[2][1:].split("v")[0] == a[1], (a[1], b[1]))
    check("the guest's view is the host's", a[2] == b[2], (a[2], b[2]))
    check("the guest's checkpoints: a co-op world, no co-op save yet", a[3].startswith("coop - "), a[3])
    # 2. the guest in play, the host's new game arrives (Hardcore, first person)
    print(lua("B", f'coop8_send_event("lobbystart new d{HARD}vf " .. tostring(os.time()) .. "777 1") return "sent"'), flush=True)
    # (the whole trip, play -> main menu -> the new game loading, took 6.6 s on 2026-12-21: one look after 8 s came
    # too late and read "in play" again; looked for from the start now)
    went, t0 = "true", time.time()
    while went != "false" and time.time() - t0 < 20:
        went = lua("A", "return tostring(coop8_in_play() == true)")
        time.sleep(0.3)
    check("in play, the guest leaves for the main menu", went == "false", (went, round(time.time() - t0, 1)))
    okA = wait_play("A", 240)
    time.sleep(5)
    a = lua("A", STATE).split("|")
    check("and is in the host's new game: Hardcore, first person", okA and a[1] == str(HARD) and a[2] == "false", a)
    for c in "AB":
        lua(c, "coop8_session_fake = nil return 1")
    check("saves unchanged", saves() == before)
    print(f"TAN {sum(results)}/{len(results)}")


if __name__ == "__main__":
    main()
