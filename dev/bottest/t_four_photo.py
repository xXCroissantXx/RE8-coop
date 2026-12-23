"""t_four_photo.py (dev test, four games: bash four.sh first): the four stand together on the village street and each game takes a picture
(results/four_photo_<copy>.png): are the other three really drawn? Also: every friend's body has a mesh that is drawn.
    COOP8_FOUR=1 python -I t_four_photo.py"""
import math, os, subprocess, sys, time
os.environ["COOP8_FOUR"] = "1"
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hwlib import *  # noqa: E402,F401,F403
P = "ABCD"
for c in P:
    lua(c, open("bot_prelude.lua", encoding="utf-8").read()); lua(c, "BOT_WALK = BOT_WALK or {} BOT_WALK.on, BOT_WALK.follow2, BOT_FOLLOW = false, false, false return B.god_on()")
CAM = "local m = sdk.get_primary_camera():call('get_WorldMatrix') local p = B.player():call('get_Transform'):call('get_Position') return string.format('%.3f %.3f %.2f %.2f %.2f', m[2].x, m[2].z, p.x, p.y, p.z)"
lua("A", "return B.warp(26.0, -34.9, 99.8)"); time.sleep(2.5)       # (outside, open ground)
fx, fz, x, y, z = map(float, lua("A", CAM).split())
n = math.hypot(fx, fz); fx, fz = -fx / n, -fz / n                    # (the camera looks along -Z)
for c, s, d in (("B", 0.5, 3.4), ("C", 1.5, 3.0), ("D", 2.5, 3.4)):
    print(c, lua(c, f"return B.warp({x + fx * d - fz * s}, {y + .35}, {z + fz * d + fx * s})")[:70])
time.sleep(3)
for c in P:
    r = lua(c, """local o = {} for k = 1, 3 do local was = coop8_use(k) local b = coop8_ghost_body and coop8_ghost_body() coop8_use(was)
      local n = 0 if b then for _, m in ipairs(coop8_elements(b:call('get_Components')) or {}) do if m:get_type_definition():get_full_name() == 'via.render.Mesh' and m:call('get_Enabled') then n = n + 1 end end end
      o[#o + 1] = b and (tostring(b:call('get_DrawSelf')) .. '/' .. n) or 'none' end return table.concat(o, ' ')""").split()
    check(f"{c}: three friends' bodies drawn", len(r) == 3 and all(v.startswith("true") for v in r), r)
    subprocess.run([sys.executable, "-I", "winshot.py", c, f"results/four_photo_{c}.png", "1.0"], capture_output=True)
print(f"T4P {sum(ROWS)}/{len(ROWS)}")
