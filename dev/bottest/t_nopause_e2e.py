"""t_nopause_e2e.py (dev test, owner 2026-12-20: in co-op the game doesn't pause for the inventory or the pause menu). Bot B in
play (the village save), REAL keys to its window only (botkeys: only after the owner has been idle). The friend being
linked is stood in for (coop8_nopause_on), the rest is the mod's own code (coop8_pausemenu.lua). The bot's
auto-unpause is off while it runs.

1. linked, Esc: the pause menu shows and the game goes on (the player's clip frame moves over 1 s; PauseProxy still
   counts it as paused, so the screens work as usual);
   Esc closes it;
2. linked, Tab: the inventory shows and the game goes on; Tab closes it; the pause status is back to 0;
3. linked, Tab again: the inventory opens again (the first try at this left the status "paused" and Tab did nothing);
4. alone, Esc: the game's own pause (the clip frame stands still, isPause true); Esc closes it; status 0;
5. alone, Esc, then linked while the pause menu is open: the game goes on; Esc closes it; Tab opens the inventory.
Prints PASS / FAIL lines and "TNP n/m".
    python -I t_nopause_e2e.py"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
import botkeys  # noqa: E402

results = []
C = "B"


def lua(code, t=15):
    ok, r = v8bots.lua(C, code, t)
    return str(r).strip()


def check(name, ok, info=""):
    results.append(bool(ok))
    print(("PASS " if ok else "FAIL ") + name + (": " + str(info) if info != "" else ""), flush=True)


Q = ("local px = sdk.find_type_definition('app.PauseProxy') local gm = sdk.get_managed_singleton('app.GUIManager') "
     "local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene') "
     "local pg = sc:call('findGameObject(System.String)', 'GUIPause') "
     "local pm = sdk.get_managed_singleton('app.PropsManager'):get_field('<Player>k__BackingField') "
     "local l = pm:call('getComponent(System.Type)', sdk.typeof('via.motion.Motion')):call('getLayer', 0) "
     "return string.format('%.2f', l:call('get_Frame')) .. ' ' .. tostring(l:call('get_MotionID')) .. ' ' .. tostring(px:get_method('get_isPause'):call(nil)) .. ' ' "
     ".. tostring(px:get_method('get_pauseStatusBits'):call(nil)) .. ' ' .. tostring(gm:call('isShowingGUIInventory')) .. ' ' .. tostring(pg ~= nil and pg:call('get_DrawSelf'))")


def state():
    f, mid, paused, status, inv, pause = lua(Q).split()
    return {"frame": float(f), "clip": mid, "paused": paused == "true", "status": int(status), "inv": inv == "true", "pause": pause == "true"}


def moving():
    a = state()
    time.sleep(1.0)
    b = state()
    return (a["frame"] != b["frame"] or a["clip"] != b["clip"]), b


def keys(*k):
    botkeys.send(C, "seq", list(k))


def linked(on):
    lua("coop8_nopause_on_real = coop8_nopause_on_real or coop8_nopause_on "
        f"coop8_nopause_on = function() return {'true' if on else 'false'} end return 1")


def main():
    lua("if bot and bot.unpause then bot.unpause.on = false end return 1")
    if lua("return tostring(coop8_in_play() == true)") != "true":
        print("FAIL bot B isn't in play"); return
    try:
        linked(True)
        keys("esc", "wait:2")
        mv, s = moving()
        check("1. linked: the pause menu shows and the game goes on", s["pause"] and mv, s)
        keys("esc", "wait:2")
        keys("tab", "wait:2.5")
        mv, s = moving()
        check("2. linked: the inventory shows and the game goes on", s["inv"] and mv, s)
        keys("tab", "wait:2")
        s = state()
        check("2. closed: the pause status is back to 0", not s["inv"] and s["status"] == 0, s)
        keys("tab", "wait:2.5")
        s = state()
        check("3. linked: Tab opens the inventory again", s["inv"], s)
        keys("tab", "wait:2")
        linked(False)
        keys("esc", "wait:2")
        mv, s = moving()
        check("4. alone: the game's own pause", s["pause"] and not mv and s["paused"], s)
        keys("esc", "wait:2")
        s = state()
        check("4. closed: status 0", not s["pause"] and s["status"] == 0, s)
        keys("esc", "wait:2")
        linked(True)
        time.sleep(0.5)
        mv, s = moving()
        check("5. linked while paused: the game goes on", s["pause"] and mv, s)
        keys("esc", "wait:2")
        keys("tab", "wait:2.5")
        s = state()
        check("5. then Tab opens the inventory", s["inv"], s)
        keys("tab", "wait:2")
    finally:
        lua("if coop8_nopause_on_real then coop8_nopause_on = coop8_nopause_on_real coop8_nopause_on_real = nil end "
            "if bot and bot.unpause then bot.unpause.on = true end return 1")
    print(f"TNP {sum(results)}/{len(results)}")


if __name__ == "__main__":
    main()
