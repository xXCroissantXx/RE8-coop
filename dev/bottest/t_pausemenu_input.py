"""t_pausemenu_input.py (dev test): the Co-op line in the game's PAUSE menu with the REAL mouse and keyboard, in a bot
copy that is in play (keys and clicks only to that copy's window, only after the owner has been idle; see botkeys.py).
The bot's own auto-unpause (snip/keep_unpaused.lua) is off while it runs and on again after.

    python -I t_pausemenu_input.py B

TPM1 Esc opens the pause menu: six lines, Co-op under Options, the game's data with our entry once.
TPM2 Down Down Enter on Co-op: the Co-op page (Go to my friend, Give an item, Session, Settings, Leave co-op, Back: the
     bots are linked, so Leave co-op is in Join a friend's row; v0.5).
TPM3 Settings, On screen, then Enter on its first line (the row of the game's Restart): the friend's body flips, no question box.
TPM4 Esc: the Co-op page again (the pause menu stays); Esc: the game's list, its data as before, the cursor on Co-op.
TPM5 the mouse: click Co-op, Settings, On screen, the first line (flips back, no box), right click twice: the Co-op page again.
TPM6 click Back (the last row, Quit Game's): the game's list, its data as before, no box.
TPM7 a click under a page's last line, and under the six rows, does nothing; a double click on Back (Quit Game's row):
     the game's list, and no "Quit the game?" box (review 2026-11-30: the second click took Quit Game).
TPM8 Esc on the game's list closes the pause menu (the game's own); our entry stays in its data, once.
Prints PASS / FAIL lines and "TPM n/m".
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
import botkeys  # noqa: E402

ROW_Y = [0.391, 0.445, 0.502, 0.555, 0.612, 0.666]     # the pause list's six rows (window fractions, 1128x634)
GAME_DATA = "Restart,Options,Options,Controls,Photo,Quit"


def state(c):
    ok, r = v8bots.lua(c, open(os.path.join(HERE, "snip", "pm_state.lua"), encoding="utf-8").read(), 15)
    r = str(r).strip()
    if not r.startswith("drawn="):
        return {"raw": r, "drawn": "false"}
    out = {}
    for part in r.split(" "):
        if "=" in part:
            k, v = part.split("=", 1)
            out[k] = v
    return out


def lines_now(c):
    ok, r = v8bots.lua(c, 'local p = coop8_pausemenu_top() if not p then return "-" end local t = {} for _, l in ipairs(p.lines or {}) do '
                          'local lab = type(l.label) == "function" and l.label() or l.label t[#t + 1] = tostring(lab) end return table.concat(t, ",")', 10)
    return str(r).strip()


def main(c):
    rows = []

    def check(name, ok, detail):
        rows.append(ok)
        print(("PASS " if ok else "FAIL ") + name + ": " + detail, flush=True)

    print(v8bots.lua(c, 'if bot and bot.unpause then bot.unpause.on = false end return "auto-unpause off"', 10))
    try:
        s = state(c)
        if s.get("drawn") != "true":
            botkeys.send(c, "seq", ["esc", "wait:2"])
            s = state(c)
        check("TPM1 the pause menu: Co-op under Options, once", s.get("drawn") == "true" and s.get("data") == GAME_DATA
              and s.get("count") == "6" and s.get("coop_at") == "2", str(s))
        # keyboard: from the cursor's row to Co-op
        sel = int(s.get("sel", "0")) if s.get("sel", "").isdigit() else 0
        keys = (["up", "wait:0.5"] * (sel - 2)) if sel > 2 else (["down", "wait:0.5"] * (2 - sel))
        botkeys.send(c, "seq", keys + ["enter", "wait:1.5"])
        s, ln = state(c), lines_now(c)
        check("TPM2 Enter on Co-op: the Co-op page", s.get("top") == "Co-op" and ln.startswith("Go to my friend,Give an item,Session,Settings,Leave co-op,Back"),
              f"top={s.get('top')} lines={ln}")
        body0 = s.get("body")
        botkeys.send(c, "seq", ["down", "wait:0.5", "down", "wait:0.5", "down", "wait:0.6", "enter", "wait:1.2",
                                 "down", "wait:0.6", "enter", "wait:1.2", "enter", "wait:1.5"])
        s = state(c)
        check("TPM3 Settings, On screen, Enter on its first line: the body flips, no question box",
              s.get("top").replace("_", " ") == "On screen" and s.get("body") != body0 and s.get("dialogs") == "0", f"{body0} -> {s}")
        botkeys.send(c, "seq", ["esc", "wait:1.2", "esc", "wait:1.2"])
        s1 = state(c)
        botkeys.send(c, "seq", ["esc", "wait:1.2"])
        s2 = state(c)
        check("TPM4 Esc: the Co-op page, Esc: the game's list (data as before, cursor on Co-op)",
              s1.get("top") == "Co-op" and s1.get("drawn") == "true" and s2.get("state") == "game" and s2.get("drawn") == "true"
              and s2.get("data") == GAME_DATA and s2.get("front") == "0" and s2.get("sel") == "2", f"{s1.get('top')} / {s2}")
        # the mouse
        body1 = s2.get("body")
        botkeys.send(c, "seq", [f"click:0.5:{ROW_Y[2]}", "wait:1.5", f"click:0.5:{ROW_Y[3]}", "wait:1.5",
                                 f"click:0.5:{ROW_Y[1]}", "wait:1.5", f"click:0.5:{ROW_Y[0]}", "wait:1.2"])
        s = state(c)
        flipped = s.get("body") != body1 and s.get("top").replace("_", " ") == "On screen" and s.get("dialogs") == "0"
        botkeys.send(c, "seq", [f"rclick:0.5:{ROW_Y[0]}", "wait:1.2", f"rclick:0.5:{ROW_Y[0]}", "wait:1.2"])
        s3 = state(c)
        check("TPM5 clicks: Co-op, Settings, its first line (flips, no box); right click: the Co-op page",
              flipped and s3.get("top") == "Co-op" and s3.get("drawn") == "true", f"{s} / top={s3.get('top')}")
        botkeys.send(c, "seq", [f"click:0.5:{ROW_Y[5]}", "wait:1.5"])
        s = state(c)
        check("TPM6 click Back (Quit Game's row): the game's list, data as before, no box",
              s.get("state") == "game" and s.get("data") == GAME_DATA and s.get("front") == "0" and s.get("dialogs") == "0", str(s))
        # a click under the last line of a 5-line page (Session outside a session: Quick join, Search sessions, Host a
        # session, Invites, Back; Settings has 6 lines since v0.5's Friend marker) and below the 6 rows, then a double
        # click on Back
        sel = int(s.get("sel", "0")) if s.get("sel", "").isdigit() else 0
        keys = (["up", "wait:0.5"] * (sel - 2)) if sel > 2 else (["down", "wait:0.5"] * (2 - sel))
        # (the Session page's first empty row: none when it is full, e.g. with the "World check" line)
        ok, n = v8bots.lua(c, 'local l = coop8_lobby_session_lines and coop8_lobby_session_lines("pmenu") or {} return #l + 1', 10)
        n = int(str(n).strip()) if ok and str(n).strip().isdigit() else 6
        under = [f"click:0.5:{ROW_Y[n]}", "wait:1.0"] if n < 6 else []
        botkeys.send(c, "seq", keys + ["enter", "wait:1.2", "down", "wait:0.5", "down", "wait:0.6", "enter", "wait:1.3"]
                     + under + ["click:0.5:0.721", "wait:1.0"])
        sa = state(c)
        botkeys.send(c, "seq", ["esc", "wait:1.2", f"hover:0.5:{ROW_Y[5]}", "wait:0.6", "dclickhere", "wait:1.5"])
        sb = state(c)
        check("TPM7 clicks under the lines do nothing; a double click on Back: the game's list, no quit box",
              sa.get("top") == "Session" and sa.get("dialogs") == "0" and sb.get("state") == "game" and sb.get("dialogs") == "0"
              and sb.get("front") == "0" and sb.get("data") == GAME_DATA, f"{sa.get('top')}/{sa.get('dialogs')} -> {sb}")
        if sb.get("dialogs") not in ("0", None):
            botkeys.send(c, "seq", ["enter", "wait:1.5"])          # the question box's preselected No
        botkeys.send(c, "seq", ["esc", "wait:2"])
        s = state(c)
        ok, d = v8bots.lua(c, 'local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene") '
                              'local go = sc:call("findGameObject(System.String)", "GUIPause") '
                              'local pm = go and go:call("getComponent(System.Type)", sdk.typeof("app.GUIPauseMenu")) '
                              'if not pm then return "gone" end '
                              'return tostring(pm:call("getMenuData"):get_field("Items"):call("get_Count"))', 10)
        d = str(d).strip()
        check("TPM8 Esc on the game's list closes the pause menu; our entry stays, once",
              s.get("drawn") != "true" and d in ("6", "gone"), f"drawn={s.get('drawn')} data items={d}")
        # the body as it was before the test (each flip above went one way and back)
        if s.get("body") not in (None, body0):
            v8bots.lua(c, f"coop8_ghost_show = {body0} return 1", 10)
    finally:
        print(v8bots.lua(c, 'if bot and bot.unpause then bot.unpause.on = true end return "auto-unpause on"', 10))
    print(f"TPM {sum(rows)}/{len(rows)}")
    return 0 if all(rows) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "B"))
