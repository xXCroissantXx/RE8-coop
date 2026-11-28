"""ladder_down_test.py (dev only): find the input that climbs DOWN a ladder, without warping the bot.

The bot (copy B) is at the barn ladder sm81_026_VillageLadder_05 (Chapter2_1). Steps:
  1. walk to the foot (the walker), Ladder.UpStartEvent(player) puts it on the ladder; walk input climbs it up;
  2. at the top, Ladder.DownStartEvent(player) puts it back on from the top; wait until it hangs still;
  3. hold Walk + stick force and one stick axis at +1 or -1 for 2 s; report the height change;
  4. repeat 2-3 for each axis and sign.
No warps: a warp in a background copy opened a locked pause menu (2026-11-27, three times).
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots

LADDER = ("local lad for _,l in ipairs(B.find_all('app.Ladder')) do "
          "if l:call('get_GameObject'):call('get_Name'):find('Ladder_05') then lad=l end end ")
STATE = ("local go=B.player() local p=go:call('get_Transform'):call('get_Position') "
         "local L0=go:call('getComponent(System.Type)', sdk.typeof('via.motion.Motion')):call('getLayer',0) "
         "local m=B.find_all('app.GUIPauseMenu')[1] "
         "return string.format('%.2f %.2f %.2f %s %s %s', p.x, p.y, p.z, tostring(L0:call('get_Jacked')), "
         "tostring(L0:call('get_MotionID')), tostring(m and m:call('get_GameObject'):call('get_DrawSelf')))")


def lua(code, t=15):
    ok, txt = v8bots.lua("B", code, t)
    return txt.strip().splitlines()[-1] if ok and txt.strip() else ""


def state():
    s = lua(STATE).split()
    if len(s) < 6:
        return None
    return {"x": float(s[0]), "y": float(s[1]), "z": float(s[2]), "jacked": s[3] == "true", "clip": s[4], "pause": s[5] == "true"}


def wait_still(secs=8):
    last, t0 = None, time.time()
    while time.time() - t0 < secs:
        time.sleep(1)
        s = state()
        if s and last and abs(s["y"] - last["y"]) < 0.01 and s["jacked"]:
            return s
        last = s
    return state()


def climb_off_top(limit=14):
    """walk + force (climbs up) until the bot has stepped off the ladder at the top"""
    lua("ST.id=0 ST.on=true return 'x'")
    t0 = time.time()
    while time.time() - t0 < limit:
        time.sleep(1)
        s = state()
        if s and not s["jacked"]:
            break
    lua("ST.on=false return 'x'")
    time.sleep(1.5)
    return state()


def main():
    for f in ("snip/stick_axis.lua",):
        print(f, lua(open(os.path.join(HERE, f), encoding="utf-8").read(), 20))
    lua("if not ST.walk_hooked then ST.walk_hooked=true local td=sdk.find_type_definition('app.Input.InputUpdater') "
        "local wa=false sdk.hook(td:get_method('isRequested'), function(args) wa = ST.on and ST.walk and "
        "(sdk.to_int64(args[3]) & 0xFFFFFFFF)==2111799194 end, function(r) if wa then wa=false return sdk.to_ptr(1) end "
        "return r end) end ST.walk=true return 'ok'")
    s = state()
    if not (s and s["y"] > -41.0):          # not up top yet: to the foot, on, and up
        lua("BOT_WALK.follow2=true BOT_WALK.no_stuck=true BOT_WALK.target={px=4.37,py=-44.2,pz=147.83,qx=0,qy=0,qz=0,qw=1} return 'x'")
        time.sleep(8)
        lua("BOT_WALK.target=nil BOT_WALK.follow2=false return 'x'")
        print("at foot:", state())
        print("up start:", lua(LADDER + "return tostring(pcall(lad.call, lad, 'UpStartEvent', B.player()))"))
        print("hanging:", wait_still())
    else:
        lua("BOT_WALK.target=nil BOT_WALK.follow2=false return 'x'")
    print("top:", climb_off_top())
    results = []
    for axis, val in (("2037507399", 1.0), ("1751508808", 1.0), ("2037507399", -1.0), ("1751508808", -1.0)):
        s = state()
        if not s or s["pause"]:
            print("paused, stopping"); break
        if s["jacked"]:
            print("still on the ladder before a try:", s); break
        print("down start:", lua(LADDER + "return tostring(pcall(lad.call, lad, 'DownStartEvent', B.player()))"))
        s0 = wait_still()
        lua(f"ST.id={axis} ST.val={val} ST.on=true return 'x'")
        time.sleep(2)
        lua("ST.on=false return 'x'")
        s1 = state()
        r = f"axis {axis} {val:+.0f}: y {s0['y'] if s0 else '?'} -> {s1['y'] if s1 else '?'} jacked={s1 and s1['jacked']} clip={s1 and s1['clip']}"
        print(r); results.append(r)
        # back to the top for the next try
        print("   back on top:", climb_off_top())
    print("\n".join(results))


if __name__ == "__main__":
    main()
