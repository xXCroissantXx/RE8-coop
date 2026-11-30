"""t_hover_rows.py (dev probe): hover each main-menu row of a bot copy with the REAL mouse (no clicks) and print which
list index the game selects for it. Owner-idle gated (botkeys.py).

    python -I t_hover_rows.py B
"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
import botkeys  # noqa: E402

SEL = ('local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), '
       '"get_CurrentScene") local m = sc:call("findGameObject(System.String)", "GUIMainMenu"):call("getComponent(System.Type)", '
       'sdk.typeof("app.GUIMainMenu")) local sl = m:call("get_scrollList") return tostring(sl:call("get_SelectedIndex")) .. "/" .. '
       'tostring(sl:call("get_ItemCount"))')


def main(c, n=7):
    out = []
    for i in range(n):
        botkeys.send(c, "hover", ["0.501", str(round(0.552 + 0.0464 * i, 3))])
        ok, r = v8bots.lua(c, SEL, 10)
        out.append(f"row {i + 1} -> selected {r}")
        print(out[-1], flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "B"))
