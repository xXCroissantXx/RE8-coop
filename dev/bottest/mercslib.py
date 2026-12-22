"""mercslib.py (dev only): shared by the t_mercs_*.py tests. Bot B hosts, bot A is its guest (stand-in sessions, as t_rose_lobby.py)."""
import time
from hwlib import lua, snip
import merc_start as ms
RESULTS = []
FAKE = ('coop8_session_fake = { state = "%s", type = "public", lobby = "109775241000000001", owner = "%s", '
        'owner_name = "%s", peer = "%s", members = 2, chapter = "%s", error = "-" } return "fake %s"')
LOG = {"A": r"C:\RE8-coop-test2\re2_framework_log.txt", "B": r"C:\RE8-coop-test\re2_framework_log.txt"}
ST = """local c, t, s = coop8_mercs_mgr('MercenariesStageController'), coop8_mercs_mgr('TimeController'), coop8_mercs_mgr('ScoreManager') local F = coop8_mercs_fld
local r = coop8_mercs.run local function n(v) return tostring(v) end
return n(F(c, '_StageFlow')) .. ' ' .. n(F(c, 'FloorNumber')) .. ' ' .. n(t and string.format('%.2f', t:call('get_remainTimeSec'))) .. ' ' .. n(r and r.id) .. ' ' .. n(coop8_in_play())"""


PRESS = """TPRESS = nil if not TPRESS_H3 then TPRESS_H3 = true TFRAME = 0 re.on_pre_application_entry('UpdateBehavior', function() TFRAME = TFRAME + 1 end)
  for _, m in ipairs(sdk.find_type_definition('app.GUIManager'):get_methods()) do
    if m:get_name() == 'isInputRequested' and #(m:get_param_types() or {}) == 3 then
      sdk.hook(m, function(a) if not TPRESS and not TLOAD then return end local s = thread.get_hook_storage() s.h = sdk.to_int64(a[3]) & 0xffffffff s.d = a[4] end, function(ret)
        if not TPRESS and not TLOAD then return ret end
        local s = thread.get_hook_storage()
        if TLOAD and s.h == 3786011693 and s.d and os.clock() - (TLOAD_T or 0) > 1.5 then
          local o = sdk.to_managed_object(s.d)
          if o and o:get_type_definition():get_name() == 'GUISceneLoading' then TLOAD_T = os.clock() return sdk.to_ptr(1) end
        end
        if not TPRESS then return ret end
        if s.h ~= TPRESS[2] or not s.d then return ret end
        local o = sdk.to_managed_object(s.d)
        if o and o:get_type_definition():get_name() == TPRESS[1] then TPRESS.f = TPRESS.f or TFRAME if TPRESS.f == TFRAME then return sdk.to_ptr(1) end TPRESS = nil end
        return ret end)
    end end end TPRESS = { '%s', %d } return 1"""
YES, BACK = 3786011693, 1883353458


def press(c, screen, key=YES):
    """one of the mode's screens answered as by the player's key: every question of one frame"""
    lua(c, PRESS % (screen, key))


def loads_on(c):
    """from now on the loading screen's "Continue" is answered by itself"""
    lua(c, (PRESS % ("-", 0)).replace("TPRESS = { '-', 0 }", "TPRESS = nil TLOAD = true"))


def check(name, ok, info=""):
    RESULTS.append(bool(ok))
    print(("PASS " if ok else "FAIL ") + name + (": " + str(info) if info != "" else ""), flush=True)
    return bool(ok)


OK_DIALOG = """local s = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
for _, d in ipairs(coop8_elements(s:call('findComponents(System.Type)', sdk.typeof('app.GUIDialog')))) do if d:call('get_GameObject'):call('get_DrawSelf') then return 'box' end end return '-'"""


def boxes_ok(cs, done, secs):
    """the game's message boxes (a rank, something unlocked) answered with OK as they come, until done()"""
    end, n = time.time() + secs, 0
    while time.time() < end:
        for c in cs:
            if lua(c, OK_DIALOG) == "box": press(c, "GUIDialog"); n += 1
        if done(): return n
        time.sleep(0.7)
    return -1


def till(c, code, want, secs, every=0.4):
    end, r = time.time() + secs, None
    while time.time() < end:
        r = lua(c, code)
        if want(r):
            return r
        time.sleep(every)
    return r


class S:
    """a game's place in the mode: flow, floor, clock, run, play"""
    def __init__(s, c):
        r = (lua(c, ST).split() + ["nil"] * 5)[:5]
        num = lambda x: float(x) if x not in ("nil", "") else None
        try:
            s.flow, s.floor, s.left = num(r[0]), num(r[1]), num(r[2])
        except ValueError:
            s.flow = s.floor = s.left = None
        s.run, s.play = r[3], r[4] == "true"

    def __repr__(s):
        return f"flow {s.flow} floor {s.floor} clock {s.left} run {s.run} play {s.play}"


def until(cs, want, secs):
    end = time.time() + secs
    while time.time() < end:
        ss = [S(c) for c in cs]
        if all(want(s) for s in ss):
            return ss
        time.sleep(0.4)
    return ss


def fakes(host="B", guest="A", chapter="-"):
    lua(host, FAKE % ("hosting", "2", "Bot B", "1", "-", "hosting"))
    lua(guest, FAKE % ("joined", "2", "Bot B", "2", chapter, "joined"))


def answer_boxes(cs, done, secs):
    """the mode's first "Save successful." box answered as the player would, until done()"""
    end = time.time() + secs
    while time.time() < end:
        for c in cs:
            if lua(c, ms.FLOW) == "0 12":
                time.sleep(1.0); lua(c, ms.OK_BOX)
        if done():
            return True
        time.sleep(0.5)
    return False


def start_together(stage=0, pick=True):
    """from both main menus: the host's lobby line, its stage; the guest follows. -> the two S"""
    for c in "AB":
        lua(c, "coop8_session_fake = nil return 1"); lua(c, ms.PRE); lua(c, snip("keep_unpaused.lua")); lua(c, open("bot_prelude.lua", encoding="utf-8").read()); lua(c, "return B.god_on()")
    time.sleep(1); fakes(); time.sleep(2.5)
    lua("A", "coop8_lobby_set_ready(true) return 1")
    lua("B", "return tostring(coop8_mercs_start(nil))")
    ok = answer_boxes("B", lambda: lua("B", "return tostring(coop8_mercs_menu())") == "true", 60)
    if not check("the host's line opens the mode", ok):
        return None
    time.sleep(1.5)
    loads_on("A"); loads_on("B"); lua("B", ms.TITLE_OFF)
    lua("B", f"local g = MU('GameFlowManager') g:call('requestLoad', {stage}) g:call('StartMercenaries') return ''")
    phase = lambda: lua("A", "return tostring(coop8_mercs.go and coop8_mercs.go.phase)")
    ok = answer_boxes("A", lambda: phase() in ("pick", "load"), 70)
    if not check("the guest's game follows to the character screen", ok, phase()):
        return None
    if not pick:
        return True
    time.sleep(2)
    lua("A", ms.CONFIRM); press("A", "GUIRogueCharacterSelect")
    return until("BA", lambda s: s.flow == 17 and s.play, 50)


def end(name):
    for c in "AB":
        errs = [x for x in open(LOG[c], encoding="utf-8", errors="replace").read().splitlines() if "coop8_" in x and (" error: " in x or "attempt to" in x)]
        check(f"no script errors in {c}", not errs, errs[-1][-200:] if errs else "")
    print(f"{name} {sum(RESULTS)}/{len(RESULTS)}")
