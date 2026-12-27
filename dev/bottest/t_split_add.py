"""t_split_add.py (dev test, COOP8_PACK=1): player 2 added from player 1's lobby in the installed package (split_pack.py start first): the real plugin
starts the real helper, that makes the copy and starts the second game. Player 1's game saves nothing (guard), player 2's only into win64_save_split2.
    python -I -X utf8 t_split_add.py add | remove | lost | helper | reset | quick | kill      (each leaves the games as the next one needs them)"""
import json, os, subprocess, sys, threading, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); os.environ["COOP8_PACK"] = "1"
import start_pair as sp, v8bots  # noqa: E402
bad = []
DATA = os.path.join(v8bots.COPIES["A"], "reframework", "data")
OUT = os.path.join(HERE, "results", "split_add"); os.makedirs(OUT, exist_ok=True)


def ok(what, good, more=""):
    print("PASS" if good else "FAIL", what, more, flush=True); good or bad.append(what); return good


def lua(c, code, secs=10):
    try: return v8bots.lua(c, code, secs)[1]
    except Exception as e: return f"({type(e).__name__})"


def till(f, secs, every=0.2):
    t = time.time()
    while time.time() - t < secs:
        r = f()
        if r: return time.time() - t or 0.001
        time.sleep(every)
    return None


def kv(name):
    for _ in range(40):
        try: return dict(l.split("=", 1) for l in open(os.path.join(DATA, name), encoding="utf-8").read().splitlines() if "=" in l)
        except OSError: time.sleep(0.05)
    return {}


def helpers():
    r = subprocess.run(["powershell", "-NoProfile", "-Command", "Get-CimInstance Win32_Process -Filter \"Name='powershell.exe'\" | Where-Object { $_.CommandLine -like '*-Do serve*RE8-split-test*' -and $_.ProcessId -ne $PID } | ForEach-Object { $_.ProcessId }"], capture_output=True, text=True)
    return [int(x) for x in r.stdout.split()]


def phase(): return lua("A", "local p, m = coop8_split_phase() return p .. '|' .. tostring(m)")
def is_phase(w): return lambda: phase().startswith(w + "|")
def pids(): return sp.copy_pids()
def kill(pid): subprocess.run(["taskkill", "/F", "/PID", str(pid)], capture_output=True)


GAME = r'''local r = sdk.get_native_singleton('via.render.Renderer') local td = sdk.find_type_definition('via.render.Renderer')
local function g(n) return sdk.call_native_func(r, td, n) end local rc = g('get_RenderConfig')
local view = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_MainView')
return table.concat({ 'window=' .. tostring(g('get_WindowMode')), 'display=' .. tostring(g('get_FullScreenDisplayMode')), 'hdr=' .. tostring(g('get_HDRMode')), 'view=' .. tostring(view:call('get_DisplayType')),
'fps=' .. math.floor(sdk.find_type_definition('via.Application'):get_method('get_MaxFps'):call(nil) + 0.5), 'tex=' .. tostring(rc:call('get_TextureQuality')), 'shadow=' .. tostring(rc:call('get_ShadowQuality')), 'up=' .. tostring(rc:call('get_UpscaleType')) }, ' ')'''
PLACE = "return tostring(fs.read('coopnet_status.txt'):match('\\nwindow=([%-%d,]+)'))"
WAS = os.path.join(OUT, "before.json")


def front():      # player 1's game in front, as it is for whoever plays it (only while nobody is at the PC)
    if sp.idle_seconds() < 45: print("   (someone is at the PC: the game isn't put in front)"); return False
    h = sp.window_of(pids()["A"]); return sp.bring_to_front(h[0] if isinstance(h, tuple) else h)


def as_before(what, secs=25, click=False):      # click: nothing had player 1's game in front before, as after a crash behind other windows
    want = json.load(open(WAS)); full = "window=1 " in want[0]
    def now(): return [lua("A", GAME)] if full else [lua("A", GAME), lua("A", PLACE)]      # (full screen has no window's place)
    if click: front()
    t = till(lambda: now() == want[:len(now())], secs, 1)
    ok(what + ": player 1's window and settings as before", t is not None, f"{round(t, 1)} s" if t else str((want, now(), "front " + str(sp.user32.GetForegroundWindow()), "idle " + str(round(sp.idle_seconds())))))
    ok(what + ": the note is empty", till(lambda: lua("A", "return tostring((fs.read('coop8_split_before.txt') or ''):len())") == "0", 8) is not None)


def box(c):
    import mercslib as ml
    return lua(c, ml.OK_DIALOG) == "box"


def answer(c):
    import mercslib as ml
    for _ in range(6):
        if not box(c): return True
        ml.press(c, "GUIDialog"); time.sleep(1.2)
    return False


def pick(label, of="coop8_lobby_session_lines('main')"):
    return lua("A", "for _, l in ipairs(%s) do local t = l.label if type(t) == 'function' then t = t() end if t == [[%s]] then l.run() return 'picked' end end return 'no such line'" % (of, label))


def shot(name):
    for c in pids():
        subprocess.run([sys.executable, "-I", os.path.join(HERE, "winshot.py"), c, os.path.join(OUT, f"{name}_{c}.png"), "0.5"], capture_output=True)


def halves(what):
    a = lua("A", PLACE).split(",")
    r = lua("B", PLACE).split(",")
    ok(what + ": one half each", len(a) == 5 and len(r) == 5 and a[2:4] == r[2:4] and int(a[1]) + int(a[3]) == int(r[1]) and a[0] == r[0] and a[:3] == monitor()[:3] and int(a[3]) == int(monitor()[3]) // 2, str((a, r, monitor())))


def monitor():
    """x, y, width, height of the monitor player 1's game is on, now (the tests took the middle one for granted until 2026-12-27)"""
    import ctypes
    from ctypes import wintypes as w
    class I(ctypes.Structure): _fields_ = [("n", w.DWORD), ("all", w.RECT), ("work", w.RECT), ("f", w.DWORD)]
    h = sp.window_of(pids()["A"]); h = h[0] if isinstance(h, tuple) else h
    u = ctypes.WinDLL("user32"); u.MonitorFromWindow.restype = ctypes.c_void_p; u.MonitorFromWindow.argtypes = [ctypes.c_void_p, w.DWORD]
    i = I(); i.n = ctypes.sizeof(I); u.GetMonitorInfoW(ctypes.c_void_p(u.MonitorFromWindow(h, 2)), ctypes.byref(i)); r = i.all
    return [str(x) for x in (r.left, r.top, r.right - r.left, r.bottom - r.top)]


CAM = "local c = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_MainView'):call('get_PrimaryCamera') local m = c:call('get_ProjectionMatrix') return string.format('%.3f', m[1].y / m[0].x)"


def full_screen():
    """player 1's game in full screen at another size than the desktop's, the monitor with it (add full; the helper measured it then, 2026-12-27)"""
    desk = monitor(); front(); time.sleep(1)
    R = "local r, t = sdk.get_native_singleton('via.render.Renderer'), sdk.find_type_definition('via.render.Renderer') sdk.call_native_func(r, t, '%s', %d) return 1"
    if lua("A", "return tostring((fs.read('coopnet_status.txt') or ''):match('\\nfront=1') ~= nil)") != "true": ok("player 1's game in front", False); sys.exit(1)      # (full screen behind another window hangs it)
    for mode in (64, 40, 90, 20):
        lua("A", R % ("set_FullScreenDisplayMode", mode)); lua("A", R % ("set_WindowMode", 1)); time.sleep(4)
        if monitor()[2:] != desk[2:]: break
    ok("full screen at another size than the desktop's", "window=1 " in lua("A", GAME) and monitor()[2:] != desk[2:], f"{monitor()} desktop {desk}")
    return desk


def whole(what, c="A"):
    """one game on the whole monitor, the other under it (owner 2026-12-26: split only while both play)"""
    want = {"A": "1", "B": "2"}[c]
    S = "return tostring(coop8_split_show())"
    def good():
        at = lua(c, PLACE).split(",")
        return lua("A", S) == want and (what == "adding" or lua("B", S) == want) and at[:4] == monitor()
    t = till(good, 6)
    ok(f"{what}: player {want}'s game on the whole screen", t is not None, str((lua("A", "return tostring(coop8_split_show())"), lua("B", "return tostring(coop8_split_show())"), lua("A", PLACE), lua("B", PLACE))))


def b_menu(what):
    """the second game gets to its main menu and is Ready all by itself: nobody sees it"""
    t = till(lambda: "B" in pids() and sp.wait_gui("B", "GUIMainMenu", 1), 200, 1)
    ok(what + ": Ready by itself", till(lambda: lua("B", "return tostring(coop8_lobby_ready())") == "true", 25) is not None)
    return ok(what + ": player 2 at the main menu", t is not None, f"{t and round(t)} s")


def linked(what):
    want = "hosting|local|2", "joined|local|2"
    S = "local s = coop8_session() return s.state .. '|' .. s.type .. '|' .. #s.members_list"
    t = till(lambda: (lua("A", S), lua("B", S)) == want, 30)
    ok(what + ": both in the lobby", t is not None, str((lua("A", S), lua("B", S))))
    ok(what + ": the lobby is shown to both", till(lambda: [lua(c, "return tostring(coop8_gamemenu_lobby_shown())") for c in "AB"] == ["true"] * 2, 15) is not None)


def add(what="add"):
    if sp.wait_gui("A", "GUIMainMenu", 5) is False: ok("player 1 at the main menu", False)
    if lua("A", "return coop8_session().state") == "none" and what == "add":
        lua("A", "for _ = 1, 9 do coop8_gamemenu_back('main') end return 1"); time.sleep(0.6)
        lua("A", "coop8_gamemenu_open('main', coop8_lobby_root_page()) coop8_gamemenu_open('main', coop8_lobby_pages.host('main')) return 1"); time.sleep(0.6)
        ok("Host a session has Split screen", pick("Split screen", "coop8_lobby_pages.host('main').build()") == "picked")
    else:
        ok("the lobby has the line", pick("Add a player on this PC") == "picked")
    ok("the helper answers", till(lambda: kv("coop8_split_helper.txt").get("phase") == "idle", 12) is not None, str(kv("coop8_split_helper.txt")))
    time.sleep(0.8); shot(what + "_page")
    ok("one helper", len(helpers()) == 1, helpers())
    t0 = time.time(); r = pick("Add player 2", "coop8_split_page('main', 1).build()"); ok("Add player 2", r == "picked", r)
    t = till(lambda: lua("A", GAME).startswith("window=0") and " view=0 " in lua("A", GAME), 5)
    ok("player 1's window at once", t is not None and t < 3, f"{t and round(t, 1)} s")
    ok("adding", till(is_phase("starting"), 3) is not None, phase()); whole("adding"); time.sleep(1.5); shot(what + "_starting")
    print("   card:", lua("A", "local c = coop8_lobby_info().card return c.head .. ' / ' .. c.sub"))
    says = set()
    t = till(lambda: says.add(phase()) or phase().startswith(("on|", "failed|")), 240, 0.5)
    ok("player 2's game is there", phase().startswith("on|"), f"{round(time.time() - t0)} s; " + "; ".join(sorted(says)))


def errors(what):
    for c in "AB":
        p = os.path.join(v8bots.COPIES[c], "re2_framework_log.txt")
        if os.path.exists(p):
            e = [l.strip()[-200:] for l in open(p, encoding="utf-8", errors="replace") if ("[coop8_" in l or "[CoopNet" in l) and "rror" in l.replace("error=-", "")]
            ok(f"{what}: no errors in {c}", not e, str(e[-3:]) if e else "")


def mute():      # (the helper starts player 2's game: its sound off as soon as it has one)
    while True:
        subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", os.path.join(HERE, "mute_bots.ps1")], capture_output=True); time.sleep(3)


threading.Thread(target=mute, daemon=True).start()
part = sys.argv[1]
if part == "add":
    desk = full_screen() if "full" in sys.argv[2:] else None
    json.dump([lua("A", GAME), lua("A", PLACE), lua("A", CAM)], open(WAS, "w")); print("before", json.load(open(WAS)))
    add(); b_menu("add"); linked("add"); time.sleep(1); whole("add"); shot("both")
    if desk: ok("the monitor has the desktop's size again, player 1's game all of it", monitor() == desk == lua("A", PLACE).split(",")[:4], f"{monitor()} {lua('A', PLACE)}")
    r = lua("B", "local s = coop8_split return s.save .. ' ' .. tostring(s.gate and s.gate())"); ok("player 2 can only save in their own folder", r == "ok true", r)
elif part == "remove":
    n = pids().get("B"); front(); ok("it asks", pick("Remove player 2") == "picked")
    pick("Yes, remove player 2", "coop8_split_remove_page('main').build()"); t = till(lambda: "B" not in pids(), 15); ok("player 2's game closes", n and t is not None, f"{t and round(t, 1)} s")
    as_before("remove"); ok("off", phase().startswith("off|"), phase()); ok("player 1's game goes on", "A" in pids())
    time.sleep(1); shot("removed"); print("   session:", lua("A", "local s = coop8_session() return s.state .. ' ' .. s.type"))
elif part == "lost":
    kill(pids()["B"]); t = till(is_phase("lost"), 10); ok("it's noticed", t is not None, phase()); as_before("lost")
    r = lua("A", "return coop8_session().type .. ' ' .. tostring(coop8_split_linked())"); ok("the two games' session stays", r == "local true", r); time.sleep(0.5); shot("lost")
    ok("Bring player 2 back", pick("Bring player 2 back") == "picked"); ok("back", till(is_phase("on"), 120, 0.5) is not None, phase()); b_menu("back"); linked("back"); whole("back")
elif part == "helper":
    h, b = helpers(), pids().get("B"); [kill(x) for x in h]; t = till(lambda: helpers() and helpers() != h, 25, 1); ok("another helper", t is not None, f"{t and round(t)} s"); time.sleep(4)
    ok("nothing else happened", pids().get("B") == b and is_phase("on")(), phase()); whole("helper")
elif part == "reset":
    b = pids().get("B")
    lua("A", "coop8_split.on, coop8_split.before = false, nil coop8_split = nil return 1"); src = os.path.join(v8bots.COPIES["A"], "reframework", "autorun", "coop8_split.lua")
    lua("A", open(src, encoding="utf-8").read(), 15); ok("the scripts reset: picked up again", till(is_phase("on"), 12) is not None, phase()); time.sleep(6)
    ok("still half", " view=0 " in lua("A", GAME) and pids().get("B") == b, lua("A", GAME)); whole("reset")
elif part == "quick":
    c = "{ inputs = { 'keyboard', 'pad' }, screen = 'stacked', fps = 60 }"
    for _ in range(3): lua("A", f"coop8_split_add({c}) return 1"); time.sleep(0.7); lua("A", "coop8_split_remove() return 1"); time.sleep(0.4)
    time.sleep(9); ok("on and off three times: off", phase().startswith("off|") and "B" not in pids(), str((phase(), pids()))); as_before("quick")
elif part == "kill":
    kill(pids()["A"]); time.sleep(4); ok("player 2's game goes on for a moment", "B" in pids()); t = till(lambda: "B" not in pids(), 20); ok("then it closes", t is not None, f"{t and round(t + 4)} s")
    ok("and the helper ends", till(lambda: not helpers(), 12) is not None, helpers())
elif part == "inplay":      # (both in play, t_split_game.py continue: player 2's game dies, comes back into player 1's world, is removed)
    from hwlib import into_play, info
    st = json.load(open(WAS)); cam = CAM
    mw, mh = (int(x) for x in monitor()[2:]); W, HALF = st[2], f"{mw / (mh // 2):.3f}"
    ok("both in play", lua("A", "return tostring(coop8_in_play())") == lua("B", "return tostring(coop8_in_play())") == "true"); halves("in play"); shot("play")
    ok("the picture fits the half", till(lambda: lua("A", cam) == HALF and lua("B", cam) == HALF, 5) is not None, lua("A", cam) + " " + lua("B", cam))
    front(); time.sleep(1); kill(pids()["B"]); ok("it's noticed", till(is_phase("lost"), 10) is not None, phase()); as_before("lost in play"); ok("the picture is the whole screen's", till(lambda: lua("A", cam) == W, 5) is not None, lua("A", cam)); shot("play_lost")
    r = pick("Bring player 2 back", "coop8_lobby_session_lines('pause')"); ok("Bring player 2 back, in the pause menu", r == "picked", r)
    ok("back", till(is_phase("on"), 120, 0.5) is not None, phase()); b_menu("back in play")
    ok("player 2 in player 1's world again, by itself", till(lambda: lua("B", "return tostring(coop8_in_play() and coop8_settled(os.clock()))") == "true", 150, 1) is not None); time.sleep(4); a, b = info("A"), info("B")
    ok("side by side", ((a["x"] - b["x"]) ** 2 + (a["z"] - b["z"]) ** 2) ** .5 < 8, str((a, b))); halves("back in play"); shot("play_back")
    front(); ok("Remove player 2, in the pause menu", pick("Remove player 2", "coop8_lobby_session_lines('pause')") == "picked"); r = pick("Yes, remove player 2", "coop8_split_remove_page('pause').build()"); ok("sure", r == "picked", r)
    ok("player 2's game closes", till(lambda: "B" not in pids(), 15) is not None); as_before("removed in play"); ok("player 1 plays on", lua("A", "return tostring(coop8_in_play())") == "true" and lua("A", cam) == W, lua("A", cam))
elif part == "left":        # (both in play, before inplay: player 2 goes to the menu themselves, and has their half there until they come back)
    R, IN = "return tostring(coop8_lobby_ready())", "return tostring(coop8_in_play() == true)"
    ok("both in play", lua("A", IN) == lua("B", IN) == "true")
    lua("B", "sdk.get_managed_singleton('app.SceneTransitionManager'):call('requestMainMenuJump', false) return 1")
    ok("player 2 at the main menu", sp.wait_gui("B", "GUIMainMenu", 60)); time.sleep(4); halves("player 2 left"); shot("left")
    time.sleep(14); ok("they stay there: not Ready, not pulled back in", (lua("B", R), lua("B", IN)) == ("false", "false"), lua("B", R) + " " + lua("B", IN)); halves("still")
    ok("both are heard", [lua(c, "return tostring(coop8_split_deaf(coop8_split_player(), coop8_split_show()))") for c in "AB"] == ["false"] * 2)
    if box("B"): ok("player 2's message box answered", answer("B"))
    lua("B", "coop8_lobby_set_ready(true) return 1"); t = till(lambda: lua("B", "return tostring(coop8_in_play() == true and coop8_settled(os.clock()) == true)") == "true", 150, 1); ok("Ready: back in player 1's world", t is not None, f"{t and round(t)} s"); time.sleep(3); halves("back")
elif part == "question":    # (both in the lobby: player 2's game waits for an answer; its controller counts as there)
    lua("A", "SPLIT_Q = SPLIT_Q or coop8_split_screen coop8_split_screen = function(a, b, o) return SPLIT_Q(a, b, o, coop8_split.lobby.kept) end return 1")
    lua("B", "coop8_gamemenu_open('main', { title = 'Co-op', asks = true, build = function() return { { label = 'Not now', run = function() coop8_gamemenu_back('main') end } } end }) return 1")
    whole("a question", "B"); shot("question"); lua("A", "coop8_split.lobby.kept = true return 1"); whole("player 1 took it back"); time.sleep(3); whole("and keeps it")
    lua("B", "coop8_gamemenu_back('main') return 1"); time.sleep(1.5); ok("answered: forgotten", lua("A", "return tostring(coop8_split.lobby.kept)") == "nil"); whole("answered"); lua("A", "coop8_split_screen = SPLIT_Q return 1")
elif part == "pick":        # (both in the lobby: player 2 picks their character on the whole screen)
    R = "return tostring(coop8_lobby_ready())"
    if box("A"): ok("player 1's message box answered", answer("A"))
    if box("B"): whole("player 2's game has a message", "B"); shot("message"); ok("player 2's message box answered", answer("B"))
    whole("before"); ok("the line", pick("Player 2's character") == "picked"); whole("picking", "B"); ok("not Ready any more", lua("B", R) == "false"); shot("pick")
    heard = "return tostring(coop8_split_deaf(coop8_split_player(), coop8_split_show()))"
    ok("player 2 is heard, player 1 isn't", (lua("A", heard), lua("B", heard)) == ("true", "false")); time.sleep(6); whole("still picking", "B")
    lua("B", "for _, l in ipairs(coop8_lobby_session_lines('main')) do if l.label == 'Ready' then l.run() end end return 1"); whole("Ready"); ok("Ready stays", lua("B", R) == "true")
    ok("the line again", pick("Player 2's character") == "picked"); whole("again", "B"); lua("A", "coop8_split.lobby.own_act = 'back' return 1"); whole("taken back"); ok("Ready by itself again", till(lambda: lua("B", R) == "true", 6) is not None)
elif part == "again":
    as_before("started again", click=True)
if part != "kill": errors(part)
print("FAIL" if bad else "PASS", len(bad), "split", part); sys.exit(bool(bad))
