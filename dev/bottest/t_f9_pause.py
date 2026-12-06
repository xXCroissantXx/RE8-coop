"""t_f9_pause.py (dev test, bot B, real keys): the drawn co-op menu (F9) and the game's own menus never take the same
keys. Playtest 2026-12-05: a co-op button that should have moved the friend restarted their game instead. The drawn
menu reads the keys itself and lets them through (it never holds the game), so with the game's pause menu up, the
Enter that ran "Go to my friend" also decided the pause menu's row under its cursor: Restart, whose question box
("Restart from previous save?") takes the next Enter / Up.
Keys go only to B's window, only after the owner has been idle (botkeys.py):
  TF1 Esc: the pause menu; F9 there opens the pause menu's own Co-op page, not the drawn menu;
      Enter: the page's first line (Go to my friend), no question box;
  TF2 F9 in play: the drawn menu; Esc (the pause menu opens): the drawn menu closes at once;
  TF3 Restart's question box over the pause menu (answered with its preselected No after): F9 opens nothing.
B's auto-unpause (snip/keep_unpaused.lua) is off while it runs and on again after.

    python -I t_f9_pause.py [B]
"""
import os
import sys
import time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
import botkeys  # noqa: E402

PM_STATE = open(os.path.join(HERE, "snip", "pm_state.lua"), encoding="utf-8").read()
MENU = 'return tostring(coop8_menu_state and coop8_menu_state.open)'
GUI = ('local gm = sdk.get_managed_singleton("app.GUIManager") return "isOpen=" .. tostring(gm:call("get_isOpen")) .. '
       '" inv=" .. tostring(gm:call("isShowingGUIInventory"))')
WENT = 'return tostring(coop8_menu_state and coop8_menu_state.msg)'


def lua(c, code):
    ok, r = v8bots.lua(c, code, 15)
    return str(r).strip() if ok else "ERROR " + str(r)


def state(c):
    r = lua(c, PM_STATE)
    out = {"raw": r}
    for part in r.split(" "):
        if "=" in part:
            k, v = part.split("=", 1)
            out[k] = v
    return out


def close_all(c):
    """Back to plain play: a question box answered with its preselected No, the drawn menu shut, the pause menu shut."""
    for _ in range(4):
        s = state(c)
        if s.get("dialogs") not in (None, "0"):
            botkeys.send(c, "seq", ["enter", "wait:1.5"])
            continue
        if lua(c, MENU) == "true":
            lua(c, "coop8_menu_state.open = false return 1")
        if s.get("drawn") == "true":
            botkeys.send(c, "seq", ["esc", "wait:1.5"])
            continue
        return True
    return False


def main(c):
    rows = []

    def check(name, ok, detail):
        rows.append(ok)
        print(("PASS " if ok else "FAIL ") + name + ": " + detail, flush=True)

    print(lua(c, 'if bot and bot.unpause then bot.unpause.on = false end return "auto-unpause off"'))
    try:
        close_all(c)
        # TF1: F9 with the pause menu up
        botkeys.send(c, "seq", ["esc", "wait:2"])
        s0 = state(c)
        gui0 = lua(c, GUI)
        lua(c, "coop8_menu_state.msg = nil return 1")
        botkeys.send(c, "seq", ["f9", "wait:1.0"])
        s1, menu1 = state(c), lua(c, MENU)
        botkeys.send(c, "seq", ["enter", "wait:1.5"])
        s2, menu2, msg = state(c), lua(c, MENU), lua(c, WENT)
        check("TF1 F9 in the pause menu: its Co-op page (not the drawn menu); Enter there: Go to my friend, no box",
              s0.get("drawn") == "true" and menu1 != "true" and s1.get("top") == "Co-op" and s2.get("dialogs") == "0"
              and menu2 != "true",
              f"before: drawn={s0.get('drawn')} sel={s0.get('sel')} ({gui0}); after F9: drawn menu {menu1}, page "
              f"{s1.get('top')}; after Enter: dialogs {s2.get('dialogs')}, drawn menu {menu2}, words {msg}")
        close_all(c)
        # TF2: the drawn menu open in play, then the pause menu
        botkeys.send(c, "seq", ["f9", "wait:1.0"])
        m_open = lua(c, MENU)
        botkeys.send(c, "seq", ["esc", "wait:1.0"])
        s3, m_after = state(c), lua(c, MENU)
        check("TF2 F9 in play opens the drawn menu; the pause menu opening closes it",
              m_open == "true" and s3.get("drawn") == "true" and m_after != "true",
              f"drawn menu {m_open} -> {m_after} with the pause menu drawn={s3.get('drawn')}")
        # TF3: a question box over the pause menu (Restart's, its No preselected): F9 opens nothing there
        close_all(c)
        botkeys.send(c, "seq", ["esc", "wait:2"])
        s4 = state(c)
        if s4.get("sel") == "0" and s4.get("state") == "game":
            botkeys.send(c, "seq", ["enter", "wait:1.5"])          # Restart's question box
            s5 = state(c)
            botkeys.send(c, "seq", ["f9", "wait:1.0"])
            s6, menu6 = state(c), lua(c, MENU)
            check("TF3 F9 with a question box over the pause menu: nothing opens",
                  s5.get("dialogs") == "1" and menu6 != "true" and s6.get("state") == "game" and s6.get("dialogs") == "1",
                  f"box {s5.get('dialogs')}; after F9: drawn menu {menu6}, pause menu {s6.get('state')}, box {s6.get('dialogs')}")
        else:
            check("TF3 F9 with a question box over the pause menu: nothing opens", False,
                  f"the pause menu's cursor wasn't on Restart: {s4.get('raw')}")
    finally:
        close_all(c)
        print(lua(c, 'if bot and bot.unpause then bot.unpause.on = true end return "auto-unpause on"'))
    print(f"TF {sum(rows)}/{len(rows)}")
    return 0 if rows and all(rows) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "B"))
