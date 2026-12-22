"""t_door_event.py (dev test, both bots, ~5 min; owner 2026-12-21: "the first door you open in the village seems to be
really scrippted and isn't fully sync'd"). Both bots start Chapter2_1 and stand at the first house's door
(sm81_051_WoodDoor_00_Door_EventOpen4); the opener (A unless B is named) pushes it the game's way.

1. before: both doors untouched (logic InteractCheck, leaf shut);
2. while the opener pushes: the other game's leaf plays the opening clip (a real clip: end frame > 0, the frame moving)
   and swings, and that game's own player is never taken by an event or moved;
3. after: both doors' logic at End, the other game's leaf swung fully open, its door unlocked;
4. with "keys" (a real W held in that copy's window, so only with the owner away): the other game's player walks
   through its own door afterwards (an ordinary door from End on: it opens when walked into), no event taking it;
5. the saves are unchanged.
Prints PASS / FAIL lines and "TDE n/m".
    python -I t_door_event.py [A|B] [here] [keys]   (the opener; A. here: the bots already stand in a fresh Chapter2_1)"""
import json, os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import ch_start  # noqa: E402
import v8bots  # noqa: E402
from t_boss import saves  # noqa: E402

results = []
SPOT = (133.2, -35.7, 195.6)
OPEN_LIKE = {3232296810, 887278378, 396010129}
PRESS = ("local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene') "
         "local go = sc:call('findGameObject(System.String)', 'sm81_051_WoodDoor_00_Door_EventOpen4') "
         "local pl = sdk.get_managed_singleton('app.PropsManager'):get_field('<Player>k__BackingField') "
         "local ch = go:call('get_Transform'):call('get_Child') local r = 'no InteractFront' "
         "while ch do local g = ch:call('get_GameObject') if g:call('get_Name') == 'InteractFront' then "
         "local c = g:call('getComponent(System.Type)', sdk.typeof('app.InteractDoor')) r = 'pressed ' .. tostring(pcall(c.call, c, 'StartInteractDoor', pl)) end "
         "ch = ch:call('get_Next') end return r")


with open(os.path.join(HERE, "snip", "door_event_state.lua"), encoding="utf-8") as f:
    STATE = f.read()


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return str(r).strip()


def check(name, ok, info=""):
    results.append(bool(ok))
    print(("PASS " if ok else "FAIL ") + name + (": " + str(info) if info != "" else ""), flush=True)


def state(c):
    r = lua(c, STATE)
    try:
        return json.loads(r)
    except ValueError:
        return {"error": r[:200]}


def brief(s):
    keys = ("tree", "leaf_node", "clip", "frame", "end_frame", "leaf_angle", "angle", "state", "jacked", "event")
    return {k: (round(s[k], 1) if isinstance(s.get(k), float) else s.get(k)) for k in keys}


def done():
    print(f"TDE {sum(results)}/{len(results)}", flush=True)


def main(opener="A", here=False, keys=False):
    other = "B" if opener == "A" else "A"
    before = saves()
    for c in (opener, other):
        # ("here": both bots already stand in a fresh Chapter2_1, for a quick second look)
        if not here and not ch_start.start(c, "Chapter2_1", "fps"):
            check(c + " in play", False)
            return done()
    time.sleep(6)
    for c in "AB":
        lua(c, "if coop8_skip_scene then pcall(coop8_skip_scene, 't_door_event') end return 1")
        print(c, lua(c, "return B.warp(%s, %s, %s)" % SPOT)[:40], flush=True)
    time.sleep(14)
    a, b = state(opener), state(other)
    # 1.
    for c, s in ((opener, a), (other, b)):
        check(f"before, {c}'s door is untouched", s.get("tree") == "InteractCheck" and (s.get("leaf_angle") or 99) < 30, brief(s))
    if not all(results):
        return done()
    spot = (b["px"], b["py"], b["pz"])
    print(opener, lua(opener, PRESS), flush=True)
    # 2. the push takes ~4.7 s
    t0, frames, taken, moved, max_leaf, seen_open, clip_end = time.time(), [], False, 0.0, 0.0, False, 0
    a_event = False
    while time.time() - t0 < 14:
        b = state(other)
        if "error" not in b:
            el = time.time() - t0
            if b.get("clip") == 40 and (b.get("end_frame") or 0) > 0:
                frames.append((round(el, 1), round(b["frame"])))
                clip_end = b["end_frame"]
            taken = taken or b.get("jacked") is True or b.get("event") is True
            moved = max(moved, ((b["px"] - spot[0]) ** 2 + (b["py"] - spot[1]) ** 2 + (b["pz"] - spot[2]) ** 2) ** 0.5)
            max_leaf = max(max_leaf, b.get("leaf_angle") or 0)
            seen_open = seen_open or b.get("state") in OPEN_LIKE
            if b.get("tree") == "End" and el > 6:
                break
        if time.time() - t0 < 4:
            a_event = a_event or state(opener).get("jacked") is True
        time.sleep(0.25)
    a, b = state(opener), state(other)
    early = [f for f in frames if f[0] <= 5.0 and 0 < f[1] < clip_end]
    check("the opener's own event ran (its player was in it)", a_event, brief(a))
    check("the other game's leaf played the opening clip while the opener pushed (a real clip, its frame moving)",
          len(early) >= 2 and early[-1][1] > early[0][1], frames[:8])
    check("and swung open", max_leaf >= 90, round(max_leaf, 1))
    check("the other game's own player was never taken by an event", not taken)
    check("or moved", moved < 0.5, round(moved, 2))
    # 3.
    check("after, the opener's door is at End", a.get("tree") == "End", brief(a))
    check("and the other game's too", b.get("tree") == "End", brief(b))
    # (the door itself: the pushing game's ends held open by its event or as an open ordinary door, both seen; the
    #  other game's opens with the second kind only, and shuts by itself like any door a friend opened)
    print("the other game's door was seen open:", seen_open, flush=True)
    locked = lua(other, "local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene') "
                        "local go = sc:call('findGameObject(System.String)', 'sm81_051_WoodDoor_00_Door_EventOpen4') "
                        "return tostring(go:call('getComponent(System.Type)', sdk.typeof('app.DoorBehavior')):call('IsLocked'))")
    check("the other game's door is unlocked", locked == "false", locked)
    # 4.
    if keys:
        time.sleep(5)       # (its door, if the friend's opened it, has shut again)
        lua(other, "LOOKAT_TURNED = nil B.warp(133.0, -35.7, 195.5) LOOKAT = { 127.5, -34.3, 193.2 } LOOKAT_STOP = false return 1")
        for f in ("_lookat.lua", "door_walk_rec.lua"):
            with open(os.path.join(HERE, "snip", f), encoding="utf-8") as fh:
                print(other, lua(other, fh.read(), 20), flush=True)
            time.sleep(1.5)
        # (a real W held 4 s in that copy's window: botkeys waits until the owner has been idle)
        r = subprocess.run([sys.executable, "-I", os.path.join(HERE, "botkeys.py"), other, "seq", "hold:w:4"], capture_output=True, text=True, timeout=600)
        print((r.stdout or "").strip()[-120:], flush=True)
        time.sleep(1)
        r = lua(other, "LOOKAT_STOP = true return string.format('%.1f|%s|%s|%s', DR.best, tostring(DR.pos), table.concat(DR.states, ' '), tostring(DR.jacked == true))")
        best = r.split("|")[0]
        check("the other game's player walks through its own door afterwards (it opens when walked into)",
              best.replace(".", "").isdigit() and float(best) < 1.5 and "396010129" in r and r.endswith("|false"), r)
    # 5.
    check("saves unchanged", saves() == before)
    done()


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 and sys.argv[1] in ("A", "B") else "A", "here" in sys.argv, "keys" in sys.argv)
