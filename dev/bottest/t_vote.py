"""t_vote.py (dev test, both games in the slot-3 village): a cutscene skipped by vote, asked for in the game's own cutscene menu.
"Everyone agrees": the first player's Skip closes their menu and the scene goes on in both games; the second one's skips it in both.
"Anyone": the first one's Skip skips for both, as always.   python -I -X utf8 t_vote.py [all|anyone] [shots folder]"""
import os, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import v8bots  # noqa: E402
SCENE, good, n = "c21e210_00", 0, 0
def lua(c, s): return str(v8bots.lua(c, s, 10)[1]).strip()
def check(what, ok, seen=""):
    global good, n
    n += 1; good += bool(ok); print(("PASS " if ok else "FAIL ") + what + (f": {seen}" if seen != "" else ""), flush=True); return ok
PLAY = open("snip/_playscene.lua", encoding="utf-8").read()
MENU = """local s = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
local m for _, x in ipairs(coop8_elements(s:call('findComponents(System.Type)', sdk.typeof('app.GUIEventPauseMenu'))) or {}) do if x:call('get_GameObject'):call('get_DrawSelf') then m = x end end """
OPEN = "local gm = sdk.get_managed_singleton('app.GUIManager') local h = sdk.find_type_definition('app.GUIName'):get_field('EventPauseMenuHash'):get_data(nil) return tostring(gm:call('createGUI', h, true) ~= nil)"
CUT = "return tostring(coop8_cutscene_running(os.clock()))"
STATE = MENU + "local v = coop8_vote local px = sdk.find_type_definition('app.PauseProxy') return 'cut=' .. tostring(coop8_cutscene_running(os.clock())) .. ' menu=' .. tostring(m ~= nil) .. ' pause=' .. tostring(px:get_method('get_isPause'):call(nil)) .. ' excl=' .. tostring(sdk.get_managed_singleton('app.GUIManager'):call('isExclusiveMode')) .. ' mine=' .. tostring(v.mine) .. ' theirs=' .. tostring(v.theirs[1]) .. ' rule=' .. coop8_vote_rule_now() .. ' msg=' .. tostring(coop8_join_state and coop8_join_state.msg)"
def until(f, s=8):
    t = time.time()
    while time.time() - t < s:
        if f(): return True
        time.sleep(.25)
    return False
def cut(c): return lua(c, CUT) == "true"
def start():
    until(lambda: not cut("A") and not cut("B"), 12); time.sleep(1.5)
    for c in "AB": lua(c, f"PS_NAME = '{SCENE}' " + PLAY)      # (a friend's game doesn't play one it has seen again)
    return check("the scene runs in both", until(lambda: cut("A") and cut("B"), 8))
def skip(c, shot=None):
    o = lua(c, OPEN); up = until(lambda: "menu=true" in lua(c, STATE), 4); time.sleep(.7)
    if shot and len(sys.argv) > 2: subprocess.run([sys.executable, "-I", "winshot.py", c, os.path.join(sys.argv[2], shot), "1.0"], capture_output=True)
    r = lua(c, MENU + "if not m then return 'no menu' end m:call('onEventSkip') return 'asked'")
    return o, up, r
def rule(w):
    for c in "AB": lua(c, f"coop8_skip_rule = '{w}' return 1")
    time.sleep(1)
which = sys.argv[1] if len(sys.argv) > 1 else "all"
rule(which)
check("the same rule in both", [lua(c, "return coop8_vote_rule_now()") for c in "AB"] == [which] * 2)
if start():
    time.sleep(1)
    print("A skips:", skip("A", "vote_menu.png")); time.sleep(1.5)
    a, b = lua("A", STATE), lua("B", STATE)
    if which == "all":
        check("only a vote: the scene goes on in both", "cut=true" in a and "cut=true" in b, (a, b))
        check("A's menu is gone and the game goes on", until(lambda: "menu=false pause=false excl=false" in lua("A", STATE), 3), lua("A", STATE))
        check("A is told", "You voted to skip (1 of 2)" in a, a[-60:])
        check("B is told", "wants to skip (1 of 2). Press Skip to agree." in b, b[-80:])
        time.sleep(4.5)
        check("still going", cut("A") and cut("B"))
        print("B skips:", skip("B"))
    check("skipped in both", until(lambda: not cut("A") and not cut("B"), 5), (lua("A", STATE), lua("B", STATE)))
    check("no menu or pause left", until(lambda: all("menu=false pause=false excl=false mine=false" in lua(c, STATE) for c in "AB"), 6), [lua(c, STATE) for c in "AB"])
if which == "all":
    # only A watches: B has seen it, so B's game doesn't play it; A's own vote is enough once B's could have started
    until(lambda: not cut("A") and not cut("B"), 8); time.sleep(3)
    lua("A", f"PS_NAME = '{SCENE}' " + PLAY)
    if check("A watches alone", until(lambda: cut("A"), 6)):
        skip("A")
        check("the friend who isn't watching doesn't hold it up", until(lambda: not cut("A"), 7) and not cut("B"), lua("A", STATE))
rule("anyone")
for c, d in (("A", "RE8-coop-test2"), ("B", "RE8-coop-test")):
    e = [x for x in open(f"C:/{d}/re2_framework_log.txt", errors="replace") if "coop8_vote] error" in x]
    check(f"no script errors in {c}", not e, e[:2])
print("TV %d/%d" % (good, n))
