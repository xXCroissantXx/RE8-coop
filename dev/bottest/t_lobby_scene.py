"""t_lobby_scene.py (dev test): the lobby's checks that take a while in the game (its screen, bodies, names, idle, the view click),
one after the other on ONE bot fresh at the main menu.   python -I t_lobby_scene.py B"""
import os, re, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hwlib import lua, snip  # noqa: E402
C, OK, N = sys.argv[1] if len(sys.argv) > 1 else "B", 0, 0
for t in ["t_lobby_modes", "t_lobby_page", "t_lobbyui", "t_stage_bodies", "t_stage_mode_looks", "t_stage_tags", "t_stage_idle", "t_lobby_view_click"]:
    r = lua(C, snip(t + ".lua")).strip().splitlines()[-1]
    if r == "running":
        g = {"t_lobby_view_click": "TVC"}.get(t) or re.findall(r"([A-Z]+)\.result", snip(t + ".lua"))[0]; end = time.time() + 75
        while r in ("running", "nil") and time.time() < end:
            time.sleep(1); r = lua(C, f"return tostring({g} and {g}.result)").strip().splitlines()[-1]
        time.sleep(1.5)
    good = "PASS" in r and "FAIL" not in r; OK += good; N += 1
    print("PASS" if good else "FAIL", t, r[:300], flush=True)
print(f"TLS {OK}/{N}")
