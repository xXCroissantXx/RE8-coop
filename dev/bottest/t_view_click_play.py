"""t_view_click_play.py (dev only): the view picked by a click in the lobby is the view the game starts in.

    python -I t_view_click_play.py B       (bot B at the main menu; two starts, about 2 minutes; ends in play)

For third, then first person: the lobby shown (a stand-in session), a real mouse click on our own view icon if the view
isn't that one yet, then the game's own Continue; the game must come up in that view, and be in it 5 s later. PASS / FAIL.
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import start_pair as sp            # noqa: E402
import botkeys                     # noqa: E402
import tps_continue as tc          # noqa: E402

SHOW = """coop8_stage_pointer_fake = nil coop8_gamemenu_lobby_look(true)
coop8_stage_fake_members = { { id = "1", name = "Me", host = true, me = true, ready = true, look = "ethan", view = "fps" },
    { id = "2", name = "Friend", host = false, ready = false, look = "rose", view = "fps" } } return 1"""
AT = """local d = imgui.get_display_size() local g = math.min(d.x / 1920, d.y / 1080)
for _, t in ipairs(coop8_stage_tags()) do if t.slot == 1 and t.icon_at then
    return string.format("%s %.4f %.4f", t.view, ((d.x - 1920 * g) / 2 + t.icon_at.x * g) / d.x, ((d.y - 1080 * g) / 2 + t.icon_at.y * g) / d.y) end end
return "none" """
HIDE = "coop8_stage_fake_members = nil coop8_gamemenu_lobby_look(false) return 1"


def start(c, want):
    if not sp.wait_gui(c, "GUIMainMenu", 5):
        sp.lua(c, "local stm = sdk.get_managed_singleton('app.SceneTransitionManager') return tostring(pcall(stm.call, stm, 'requestMainMenuJump', false))")
        sp.wait_gui(c, "GUITitle", 120)
        time.sleep(1.5)
        for _ in range(6):
            sp.gui_call(c, "app.GUITitle", "onMainMenu")
            if sp.wait_gui(c, "GUIMainMenu", 15):
                break
        time.sleep(2)
    sp.lua(c, SHOW)
    at = "none"
    for _ in range(20):
        time.sleep(1)
        at = sp.lua(c, AT)
        if " " in at:
            break
    if " " not in at:
        return "no icon: " + at
    view, x, y = at.split()
    if view != want:
        botkeys.send(c, "click", [x, y])
        time.sleep(0.8)
        view = sp.lua(c, AT).split()[0]
    if view != want:
        return f"clicked, the icon says {view}, want {want}"
    sp.lua(c, HIDE)
    time.sleep(1)
    for _ in range(6):
        sp.gui_call(c, "app.GUIMainMenu", "onContinue")
        if sp.wait_gui(c, "GUIDialog", 12):
            break
    sp.gui_call(c, "app.GUIMainMenu", "onContinueDecide")
    sp.v8bots.lua(c, open(os.path.join(HERE, "snip", "nk_confirm.lua"), encoding="utf-8").read(), 20)
    end = time.time() + 200
    while time.time() < end:
        time.sleep(2)
        ok, _ = sp.in_game(c)
        if ok and not sp.transition_running(c):
            break
    sp.v8bots.lua(c, tc.CLOSE_DIALOG, 10)
    time.sleep(5)
    got = sp.lua(c, tc.IS_TPS).strip()
    return "" if got == ("true" if want == "tps" else "false") else f"in play: third person = {got}, want {want} ({sp.where(c)[:80]})"


if __name__ == "__main__":
    c = sys.argv[1]
    bad = []
    for want in ("tps", "fps"):
        r = start(c, want)
        print(f"{want}: {r or 'ok'}", flush=True)
        if r:
            bad.append(f"{want}: {r}")
    print("t_view_click_play: " + ("PASS 2 starts" if not bad else "FAIL " + "; ".join(bad)))
    sys.exit(1 if bad else 0)
