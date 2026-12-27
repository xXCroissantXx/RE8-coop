"""t_split_game.py (dev test, 2026-12-26): split screen played through its real local session, nothing stood in for it. Copies started by
fresh_split.sh, both at the main menu: A is player 1 (an ordinary game, switched on
here as the lobby does it, but with no helper: B already runs; with COOP8_PACK=1 t_split_add.py add did it for real), B is player 2, whose game finds no saves (snip/ns_hide.lua).
new: player 2 Ready, player 1's New Game on Casual takes both in. continue: both back at the menu, in the lobby by themselves; player 1
continues; player 2, with no save of their own, stands in player 1's world beside them. merc, rose: started from the lobby too. The save
guard is on: nothing is written.    python -I t_split_game.py [new continue merc rose]"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ch_start, merc_start as ms, mercslib as ml  # noqa: E402
import start_pair as sp  # noqa: E402
from hwlib import *  # noqa: E402,F401,F403
from t_auto_new import UNSTICK, CASUAL  # noqa: E402
PACK = os.environ.get("COOP8_PACK")          # the launcher's own two copies (split_pack.py): no save guard, real saves into the two split folders only
if PACK:
    ml.LOG = {c: os.path.join(d, "re2_framework_log.txt") for c, d in sp.v8bots.COPIES.items()}
PARTS = sys.argv[1:] or ["new", "continue", "merc", "rose"]
LOBBY = "return coop8_session().state .. '|' .. coop8_session().type .. '|' .. #coop8_session().members_list .. '|' .. tostring(coop8_gamemenu_lobby_shown and coop8_gamemenu_lobby_shown())"
DIFF = "return tostring(sdk.get_managed_singleton('app.GameRecordManager'):call('getDifficulty', false))"
AT = "return tostring(coop8_current_chapter())"


def errors():
    return {c: sum("[coop8_" in l and "error" in l.lower() for l in open(p, encoding="utf-8", errors="replace")) for c, p in ml.LOG.items()}


def boxes():
    """the game's own message boxes at a first start (bonuses unlocked, ...) answered with OK, as a player does"""
    n = 0
    for _ in range(12):
        seen = [c for c in "AB" if lua(c, ml.OK_DIALOG) == "box"]
        for c in seen: ml.press(c, "GUIDialog"); n += 1
        if not seen: break
        time.sleep(1.2)
    if n: print("   message boxes answered:", n)


def menus():
    """both at the main menu, each in the lobby by itself, player 2 Ready"""
    for c in "AB":
        play, drawn = lua(c, "return tostring(coop8_in_play() == true)"), sp.wait_gui(c, "GUIMainMenu", 2)
        if play == "true" or not drawn:
            print("  ", c, "in play", play, "menu drawn", drawn, "-> the main menu:", ch_start.menu(c), lua(c, "return tostring(coop8_in_play() == true)"), flush=True)
    if PACK: boxes()
    got = [ml.till(c, LOBBY, lambda r: r == w, 20) for c, w in (("A", "hosting|local|2|true"), ("B", "joined|local|2|true"))]
    check("both in the lobby by themselves", got == ["hosting|local|2|true", "joined|local|2|true"], got)
    if PACK:
        r = ml.till("B", "return tostring(coop8_lobby_ready()) .. ' ' .. tostring(coop8_split_show())", lambda r: r == "true 1", 25); check("player 2 Ready by itself, player 1's screen whole", r == "true 1", r)
    else: lua("B", "coop8_lobby_set_ready(true) return 1")
    time.sleep(1)
    waiting = lua("A", "return table.concat(coop8_lobby_not_ready(), ',')")
    check("player 1 sees player 2 ready", waiting == "", waiting)


def line(c, label, of="coop8_lobby_session_lines"):
    return lua(c, "for _, l in ipairs(%s('main')) do local t = l.label if type(t) == 'function' then t = t() end if t == '%s' then l.run() return 'picked' end end return 'no such line'" % (of, label))


def b_play(secs):
    """player 2's game into play: with the package all by itself (its loading screen isn't seen)"""
    if not PACK: return into_play("B", secs)
    return ml.till("B", "return tostring(coop8_in_play() == true and coop8_hostworld.landing == nil and coop8_settled(os.clock()) == true)", lambda r: r == "true", secs) == "true"


def split_now(what):
    if PACK: r = [ml.till(c, "return tostring(coop8_cutscene_running(os.clock())) .. ' ' .. tostring(coop8_split_show())", lambda r: r in ("false 0", "true 1"), 8) for c in "AB"]; check(what + ": split while they play, whole in a cutscene", r[0] == r[1] and r[0] in ("false 0", "true 1"), r)


def spot(c):
    a = info(c)
    return a.get("x", 0), a.get("z", 0)


before, err0 = saves(), errors()
for c in "AB":
    lua(c, "coop8_session_fake = nil return 1")
if not PACK:
    import split_on; split_on.on("keyboard", "pad")
if not PACK: lua("B", snip("ns_hide.lua")); lua("B", "NS_HIDE = true return 1")      # ("continue" needs "new" before it: their menu, drawn before this, still offers a save)
if "new" in PARTS:
    menus()
    check("player 1 picks New Game", line("A", "Start: New Game", "coop8_lobby_start_lines") == "picked"); time.sleep(2.5)
    lua("A", f"sdk.get_managed_singleton('app.GameRecordManager'):call('setDifficulty', {CASUAL}, false) return 1")
    sp.gui_call("A", "app.GUIMainMenu", "onDecideDifficulty"); time.sleep(1); lua("A", UNSTICK)
    if PACK:      # (its opening is a film, 2 minutes: one picture for both, as every cutscene)
        FILM = "return tostring(sdk.get_managed_singleton('app.MovieManagerApp'):call('get_IsPlayingFullScreenMovie')) .. ' ' .. tostring(coop8_split_show())"
        r = [ml.till(c, FILM, lambda r: r == "true 1", 60) for c in "AB"]; check("the opening film on one picture", r == ["true 1"] * 2, r)
    ok = into_play("A", 210), b_play(60)      # (the opening scene is long)
    check("a new game: both in play", all(ok), ok); split_now("a new game")
    r = [lua(c, DIFF) for c in "AB"]
    check("on player 1's difficulty", r == [str(CASUAL)] * 2, r)
    r = [lua(c, "return tostring(coop8_friend_pos and coop8_friend_pos(os.clock()) ~= nil) .. ' ' .. coop8_join_role()") for c in "AB"]
    check("each gets the other's movement, player 1 the host", r[0] == "true host" and r[1] in ("true guest", "true joiner"), r)
if "continue" in PARTS:
    if "new" in PARTS:      # (played on a little: the game's opening has other scenes still to load)
        for c in "AB": ml.till(c, "return tostring(coop8_settled(os.clock()) and not coop8_cutscene_running(os.clock()))", lambda r: r == "true", 60)
        time.sleep(15)
    menus()
    if not PACK: check("player 2 has no save", lua("B", "return tostring(coop8_coopsave_none())") == "true")
    n = info("B")["swaps"]
    # (the lobby's Continue asks the game's own question, answered with a real button; here its Yes at once, so no box stays open)
    check("player 1 continues", lua("A", "return tostring(coop8_gamemenu_call('main', 'onContinueDecide'))") == "true")
    ok = into_play("A", 120), b_play(150) if PACK else into_play("B", 150, n + 1)
    check("both in play, player 2 in player 1's world", all(ok) and info("B").get("borrowed") is True, ok)
    time.sleep(3); split_now("continued")
    (ax, az), (bx, bz) = spot("A"), spot("B")
    check("side by side, the same chapter", ((ax - bx) ** 2 + (az - bz) ** 2) ** .5 < 6 and lua("A", AT) == lua("B", AT), ((ax, az), (bx, bz), lua("A", AT), lua("B", AT)))
    r = lua("B", "local p = coop8_split_gate and 1 return coop8_split_marker and tostring(coop8_split_may_write(2, './win64_save')) .. tostring(coop8_split_may_write(2, './win64_save_split2')) or '?'")
    check("player 2's saves can only go to their own folder", r == "falsetrue", r)
if "merc" in PARTS:
    for c in "AB":
        lua(c, ms.PRE); lua(c, snip("keep_unpaused.lua")); lua(c, open("bot_prelude.lua", encoding="utf-8").read())
    menus()
    lua("A", "coop8_lobby_set_game('merc', 0) return 1"); time.sleep(1)
    r = [ml.till(c, "return coop8_lobby_info().title", lambda t: t == "The Mercenaries", 4) for c in "AB"]
    check("the mode's lobby in both halves", r == ["The Mercenaries"] * 2, r)
    if lua("B", "return tostring(coop8_mercs_known() ~= nil)") != "true": print("   (player 2's unlocks aren't known: its own screens come up)")
    # (another mode takes back player 2's Ready a moment later: picked again after that, and seen by player 1 before the start)
    time.sleep(2.5 if PACK else 1.5); PACK or lua("B", "coop8_lobby_set_ready(true) return 1"); ml.loads_on("A"); PACK or ml.loads_on("B")
    w = ml.till("A", "return table.concat(coop8_lobby_not_ready(), ',')", lambda t: t == "", 5); check("player 2 ready for the mode", w == "", w)
    check("started", line("A", "Start the stage") == "picked")
    picked = []
    def there():
        if not picked and lua("B", "return tostring(coop8_mercs.go and coop8_mercs.go.phase)") == "pick":
            picked.append(1); time.sleep(2); lua("B", ms.CONFIRM); ml.press("B", "GUIRogueCharacterSelect")
        return all(s.flow == 17 and s.play for s in (ml.S("A"), ml.S("B")))
    ok = ml.answer_boxes("AB", there, 90); a, b = ml.S("A"), ml.S("B")
    check("both in the shop, one run", ok and a.run == b.run not in ("nil", "own"), (a, b))
    for c in "AB": lua(c, "return tostring(pcall(function() coop8_mercs_mgr('GameFlowManager'):call('ReturnMainMenu') end))")
    for c in "AB": check(c + " back at the main menu", sp.wait_gui(c, "GUIMainMenu", 60))
    if PACK:      # (the game opens its Bonuses list there: player 1 closes theirs, player 2's closes by itself)
        OVER = "return tostring(coop8_lobby_screens_over())"
        r = ml.till("A", OVER, lambda r: r == "GUIBonusMenuGE", 10); time.sleep(1.5); ml.press("A", "GUIBonusMenuGE", ml.BACK)
        r = [r] + [ml.till(c, OVER, lambda r: r == "false", 15) for c in "AB"]; check("the Bonuses list: player 2's closed by itself", r == ["GUIBonusMenuGE", "false", "false"], r)
    time.sleep(3)
if "rose" in PARTS:
    menus()
    lua("A", "coop8_lobby_set_game('rose') return 1")
    r = [ml.till(c, "return coop8_lobby_info().title", lambda t: t == "Shadows of Rose", 6) for c in "AB"]
    check("her lobby in both halves", r == ["Shadows of Rose"] * 2, r)
    time.sleep(2.5); PACK or lua("B", "coop8_lobby_set_ready(true) return 1"); time.sleep(1)
    check("started", line("A", "Start the game...") == "picked")
    check("her menu opens for player 1", ml.till("A", "return tostring(coop8_rose_menu())", lambda r: r == "true", 60) == "true")
    time.sleep(3)
    lua("A", f"sdk.get_managed_singleton('app.Ch10GameRecordManager'):call('setDifficulty', {CASUAL}, false) return 1")
    lua("A", "sdk.get_managed_singleton('app.SceneTransitionManager'):call('requestNewGameJumpCh10', 'Chapter10_0', true) return 1")
    ok = into_play("A", 120), b_play(150)
    # (the main story's first scenes instead, with no chapter named: the lobby's hall had left its chapters on, 2026-12-26)
    r = [ml.till(c, AT, lambda t: t.startswith("Chapter10_"), 30) for c in "AB"]
    check("both in her story, in the same chapter", all(ok) and r[0] == r[1] and r[0].startswith("Chapter10_"), (ok, r))
if PACK:
    import split_real; check("the normal saves are as they were", split_real.check())
else:
    lua("B", "NS_HIDE = false return 1"); check("the saves on disk are as they were", saves() == before)
e = errors(); check("no script errors", e == err0, (err0, e))
sys.exit(done("split game"))
