"""main_pair.py (dev only): both bots at the start of a chapter of the main story, linked, free of scenes, still and unhurt.
    python -I main_pair.py Chapter2_6 [x y z]        (both games at the main menu or in play; fresh.sh first is the surest)"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
import ch_start as cs  # noqa: E402
from hwlib import lua, snip  # noqa: E402
FADE = """local g, fm = sdk.get_managed_singleton('app.GUIManager'), sdk.get_managed_singleton('app.FadeManager')
local l = fm:call('getLastRequestedFadeOutLabel') local on = g:call('get_isEnableFadeFlow')
if on and l and l ~= '' then pcall(fm.call, fm, 'requestFadeIn', l) end
return 'last ' .. tostring(l) .. ' step ' .. tostring(fm:call('get_step')) .. ' fade=' .. tostring(on)"""
QUIET = "BOT_WALK = BOT_WALK or {} BOT_WALK.on, BOT_WALK.follow2, BOT_FOLLOW = false, false, false return B.god_on()"


def pair(ch, spot=None):
    for c in "AB":
        if not cs.start(c, ch):
            return False
    for c in "AB":
        lua(c, QUIET); lua(c, snip("vpad.lua")); cs.past_scenes(c, 60)
    end = time.time() + 60
    while time.time() < end and sorted(lua(c, "return tostring(coop8_join_role())") for c in "AB") != ["guest", "host"]:
        time.sleep(1)
    if spot:
        for i, c in enumerate("AB"):
            lua(c, "return B.warp(%f, %f, %f)" % (spot[0] + i * .7, spot[1], spot[2]))
        time.sleep(5)
    # (a chapter started this way stays behind its opening fade, and the game opens no bag behind a fade: lifted, 2026-12-23)
    for c in "AB":
        for _ in range(6):
            r = lua(c, FADE)
            if r.endswith("fade=false"):
                break
            time.sleep(1)
        print(c, r, flush=True)
    print("roles", [lua(c, "return tostring(coop8_join_role())") for c in "AB"], [cs.state(c).get("flows") for c in "AB"], flush=True)
    return True


if __name__ == "__main__":
    a = sys.argv[1:]
    print("ok", pair(a[0], [float(v) for v in a[1:4]] or None))
