"""t_rose_host_only.py (dev test, both bots, ~4 min; owner 2026-12-21: "only the host should hold baby rose and only he
should get the little cutscene while walking up the stairs but the other players hear it and have that flag checked").
One bot hosts (coop8_session_fake "hosting"; B unless A is named), the other is the guest ("joined"); the host's New Game
takes the guest in (t_auto_new's way). The bots' views differ (first / third person), so both ways round are run.

1. the opening scene skipped: B carries Rose; A's arms are empty, its own Rose hidden, B's drawn on B's body in A's game;
2. B walks into the zone at the foot of the stairs: B's game plays the moment (pre-fussy, the rocking) and its zone goes
   off; A's game plays none of it, hears Rose's sounds, and its zone is off too;
3. A walks into the upstairs zone itself: nothing happens in A's game, the zone stays on;
4. A leaves the session: Rose is back in its arms; joined again: taken again;
5. B puts Rose in the crib: A's game plays the host's scene with Rose, who ends in A's crib; both on c01_Main 400;
6. the saves are unchanged.
Prints PASS / FAIL lines and "TRH n/m".
    python -I t_rose_host_only.py [A|B]        (the host; B)"""
import json, os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import ch_start  # noqa: E402
import start_pair as sp  # noqa: E402
import v8bots  # noqa: E402
from t_boss import saves  # noqa: E402
from hwlib import into_play  # noqa: E402
from t_auto_new import FAKE, UNSTICK, CASUAL  # noqa: E402

results = []


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return str(r).strip()


def check(name, ok, info=""):
    results.append(bool(ok))
    print(("PASS " if ok else "FAIL ") + name + (": " + str(info) if info != "" else ""), flush=True)


def state(c):
    r = lua(c, "local s = coop8_carry_state() local f = coop8_story_flows() s.flow = tonumber(f.c01_Main) "
               "s.event = coop8_event_running(os.clock()) == true s.n = TRH return json.dump_string(s)")
    try:
        return json.loads(r)
    except ValueError:
        return {"error": r[:200]}


def until(c, pred, secs, step=0.5):
    t0, s = time.time(), {}
    while time.time() - t0 < secs:
        s = state(c)
        if "error" not in s and pred(s):
            return True, s
        time.sleep(step)
    return False, s


COUNT = ("if not TRH_HOOK then TRH_HOOK = true TRH = {} local td = sdk.find_type_definition('app.Pl5000Updater') "
         "for _, mn in ipairs({ 'requestPreFussy', 'requestFussy', 'requestDandle' }) do "
         "sdk.hook(td:get_method(mn), function() TRH[mn] = (TRH[mn] or 0) + 1 end, function(r) return r end) end end "
         "TRH.requestPreFussy, TRH.requestFussy, TRH.requestDandle = 0, 0, 0 return 'counting'")
CRIB = ("local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene') "
        "local bed = sc:call('findGameObject(System.String)', 'sm84_054_BabyBed_00_Event') local ch = bed:call('get_Transform'):call('get_Child') local found "
        "while ch do local g = ch:call('get_GameObject') if g:call('get_Name') == 'InteractNormal' then found = g end ch = ch:call('get_Next') end "
        "local c = found:call('getComponent(System.Type)', sdk.typeof('app.InteractNormal')) "
        "local pl = sdk.get_managed_singleton('app.PropsManager'):get_field('<Player>k__BackingField') "
        "return 'crib pressed ' .. tostring(pcall(c.call, c, 'OnSuccessInteract', pl))")
STAIRS, UPSTAIRS, AT_CRIB, AWAY = "-1.9, -500.3, 5.3", "-3.8, -496.3, -8.0", "-11.3, -496.3, -7.1", "-6.0, -500.3, 5.0"


def main(host="B"):
    before = saves()
    guest = "A" if host == "B" else "B"
    hid = "2" if host == "B" else "1"
    with open(os.path.join(HERE, "bot_prelude.lua"), encoding="utf-8") as f:
        prelude = f.read().lstrip("﻿")
    for c in "AB":
        lua(c, "coop8_session_fake = nil return 1")
    print(lua("A", UNSTICK), lua("B", UNSTICK))
    print("menus:", ch_start.menu("A"), ch_start.menu("B"), flush=True)
    time.sleep(3)
    print(lua(host, FAKE % ("hosting", hid, "Bot " + host, "9", "hosting")))
    print(lua(guest, FAKE % ("joined", hid, "Bot " + host, hid, "joined")))
    time.sleep(3)
    print(lua(guest, "coop8_lobby_set_ready(true) return 'A ready: ' .. tostring(coop8_lobby_ready())"))
    print("host:", sp.gui_call(host, "app.GUIMainMenu", "onNewGame"), flush=True)
    time.sleep(3)
    print("host:", lua(host, f"sdk.get_managed_singleton('app.GameRecordManager'):call('setDifficulty', {CASUAL}, false) return 'picked Casual'"))
    print("host:", sp.gui_call(host, "app.GUIMainMenu", "onDecideDifficulty"), flush=True)
    time.sleep(1)
    print("host:", lua(host, UNSTICK))
    okA, okB = into_play(guest, 180), into_play(host, 180)
    if not (okA and okB):
        check("both in play", False, (okA, okB))
        print(f"TRH {sum(results)}/{len(results)}")
        return
    for c in "AB":
        # (the prelude ends with its own return: a chunk of its own. Run 1 appended one, the chunk didn't compile, and the
        #  test only went on because an earlier session's prelude was still in both games)
        print(c, lua(c, prelude, 30)[:40], lua(c, COUNT))
        if lua(c, "return tostring(B ~= nil and B.warp ~= nil)") != "true":
            check("the test's own helpers are loaded in " + c, False)
            print(f"TRH {sum(results)}/{len(results)}")
            return
    time.sleep(4)
    # (the opening scene can't be skipped in its first seconds: one try, 4 s in, missed it once in four runs - the story
    #  then stood at 100 and 12 checks failed for that alone. Tried until the host's story is past it.)
    for n in range(30):
        r = lua(host, "return 'skip ' .. tostring(coop8_skip_scene('t_rose_host_only'))")
        if n == 0 or r.endswith("true"):
            print("host:", r, "(try %d)" % (n + 1), flush=True)
        if (state(host).get("flow") or 0) >= 300:
            break
        time.sleep(2)
    okB, b = until(host, lambda s: s.get("flow") == 300 and not s["event"] and s["holding"], 60)
    okA, a = until(guest, lambda s: s.get("flow") == 300 and not s["event"], 60)
    time.sleep(3)
    a, b = state(guest), state(host)
    # 1.
    check("the host carries Rose", okB and b.get("holding") is True and b.get("drawn") is True, {k: b.get(k) for k in ("flow", "holding", "drawn", "wish")})
    check("the guest's game wanted her carried, and the guest's arms are empty", okA and a.get("wish") is True and a.get("holding") is False,
          {k: a.get(k) for k in ("flow", "holding", "wish", "skipped", "took", "guest", "friend")})
    check("the guest's own Rose is hidden", a.get("drawn") is False, a.get("drawn"))
    ok, a = until(guest, lambda s: s.get("friend_copy") is True, 15)
    check("the host's Rose is drawn on the host's body in the guest's game", ok, a.get("friend_copy"))
    # 2.
    played0 = a.get("snd_played", 0)
    print("host:", lua(host, f"return B.warp({STAIRS})")[:60], flush=True)
    ok, b = until(host, lambda s: (s.get("n") or {}).get("requestDandle", 0) >= 1, 12)
    check("the host's game plays the moment on the stairs (pre-fussy, then the rocking)", ok and b["n"].get("requestPreFussy", 0) >= 1, b.get("n"))
    check("the host's zone went off", "5.3:off" in b.get("zones", ""), b.get("zones"))
    ok, a = until(guest, lambda s: "5.3:off" in s.get("zones", ""), 6)
    check("the guest's zone is off too (the flag)", ok, a.get("zones"))
    time.sleep(4)
    a = state(guest)
    check("the guest's game played none of it", sum((a.get("n") or {}).values()) == 0 and a.get("holding") is False, a.get("n"))
    check("the guest heard Rose", a.get("snd_played", 0) > played0, (played0, a.get("snd_played"), "sent by the host:", state(host).get("snd_sent")))
    # 3.
    print("guest:", lua(guest, f"return B.warp({UPSTAIRS})")[:60], flush=True)
    time.sleep(5)
    a = state(guest)
    check("the guest in the upstairs zone: nothing happens, the zone stays on", "-8.0:on" in a.get("zones", "") and sum((a.get("n") or {}).values()) == 0
          and a.get("holding") is False and a.get("zone_skips", 0) >= 1, (a.get("zones"), a.get("n"), a.get("zone_skips")))
    print("guest:", lua(guest, f"return B.warp({AWAY})")[:60], flush=True)
    time.sleep(2)
    # 4.
    lua(guest, "coop8_session_fake.state = 'none' return 1")
    ok, a = until(guest, lambda s: s.get("holding") is True and s.get("drawn") is True, 6)
    check("the session left: Rose is back in the guest's arms, drawn", ok, {k: a.get(k) for k in ("holding", "drawn", "gave", "guest")})
    lua(guest, "coop8_session_fake.state = 'joined' return 1")
    ok, a = until(guest, lambda s: s.get("holding") is False and s.get("drawn") is False, 6)
    check("joined again: taken again, hidden", ok, {k: a.get(k) for k in ("holding", "drawn", "took", "guest")})
    # 4b. the host goes through the upstairs zone on the way to the crib: it goes off in the host's game, and so the
    # guest's. (A warp into the zone's middle doesn't fire it: runs 2 to 6 stood there 12, 12, 30 and 75 s, and it went
    # off each time as the host left for the crib - a contact needs movement through its edge. Runs 5 and 6 also showed
    # the guest's already off by then, with no word from the host: the guest had stood in it in step 3 and then left
    # the session for step 4, on its own for a moment, as a game alone. Counted only when it was still on.)
    guest_was_on = "-8.0:on" in state(guest).get("zones", "")
    print("host:", lua(host, f"return B.warp({UPSTAIRS})")[:60], flush=True)
    time.sleep(3)
    print("host:", lua(host, f"return B.warp({AT_CRIB})")[:60], flush=True)
    ok, b = until(host, lambda s: "-8.0:off" in s.get("zones", ""), 10)
    check("the host through the upstairs zone: its zone goes off", ok, (b.get("zones"), b.get("n")))
    ok, a = until(guest, lambda s: "-8.0:off" in s.get("zones", ""), 6)
    if guest_was_on:
        check("and the guest's upstairs zone too", ok, a.get("zones"))
    else:
        print("NOTE the guest's upstairs zone was already off before the host's fired (not counted):", a.get("zones"), flush=True)
    time.sleep(3)
    # 5.
    print("host:", lua(host, f"return B.warp({AT_CRIB})")[:60], flush=True)
    time.sleep(3)
    print("host:", lua(host, CRIB), flush=True)
    okB, b = until(host, lambda s: (s.get("flow") or 0) >= 400 and s.get("holding") is False, 60, 1.0)
    okA, a = until(guest, lambda s: (s.get("flow") or 0) >= 400 and s.get("wish") is False, 60, 1.0)
    time.sleep(3)
    a, b = state(guest), state(host)
    check("the host put Rose in the crib (c01_Main 400)", okB, {k: b.get(k) for k in ("flow", "holding", "x", "y", "z")})
    check("the guest's game played the host's scene with her (c01_Main 400, the game's own End)", okA, {k: a.get(k) for k in ("flow", "holding", "wish", "gave", "lent")})
    d = None
    if a.get("x") is not None and b.get("x") is not None:
        d = abs(a["x"] - b["x"]) + abs(a["y"] - b["y"]) + abs(a["z"] - b["z"])
    check("the guest's Rose is in its crib, drawn, in nobody's arms", d is not None and d < 1.0 and a.get("drawn") is True and a.get("holding") is False,
          (d, a.get("drawn"), a.get("holding")))
    for c in "AB":
        lua(c, "coop8_session_fake = nil return 1")
    # 6.
    check("saves unchanged", saves() == before)
    print(f"TRH {sum(results)}/{len(results)}")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "B")
