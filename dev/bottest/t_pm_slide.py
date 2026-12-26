"""t_pm_slide.py (dev test, 2026-12-26): python -I t_pm_slide.py B : the pause menu open (one real Esc), on every page of ours the list is
stepped one round forward and one back with its own next() / prev() (what the mouse wheel calls): the rows must not slide, the selection
stays on the page's lines and wraps. (Owner 2026-12-21, main menu: the rows slid up one for good on a page shorter than the list.)
The pointer on a page: t_pm_pointer.py."""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import v8bots, botkeys
from t_pausemenu_input import state
c = sys.argv[1]
lua = lambda s: str(v8bots.lua(c, s, 10)[1]).strip()
probe = open(os.path.join(HERE, "snip", "_pm_next.lua"), encoding="utf-8").read()
rows = []
def check(name, ok, info):
    rows.append(ok); print(("PASS " if ok else "FAIL ") + name + ": " + info, flush=True)
def look():
    w = lua(probe).split(" max ")
    v = w[1].split() if len(w) > 1 else []
    return dict(zip(v[1::2], v[2::2]), max=v[0]) if v else {"raw": w[0]}
lua('if bot and bot.unpause then bot.unpause.on = false end return 1')
try:
    if state(c).get("drawn") != "true":
        botkeys.send(c, "seq", ["esc", "wait:2"])
    lua('coop8_pausemenu_open(coop8_menu_pause_page()) return 1')
    for page in ("Co-op", "Settings", "On screen"):
        if page != "Co-op":
            lua(f"for _, l in ipairs(coop8_pausemenu_top().build()) do if l.label == '{page}' then l.run() end end return 1")
        time.sleep(0.8)
        s = look(); n = int(s.get("count", 0)); y0 = s.get("row0"); got = []
        for step in ["next()"] * (n + 1) + ["prev()"] * (n + 1):
            lua(f'PMN = "{step}" return 1'); lua(probe); time.sleep(0.15)
            t = look(); got.append((t.get("sel"), t.get("scroll"), t.get("row0")))
        want = [str(i % n) for i in list(range(1, n + 2)) + list(range(n, -1, -1))] if n else []
        check(f"SLIDE {page} ({n} lines, ItemMax {s.get('max')})", [g[0] for g in got] == want and all(g[1] == "0" and g[2] == y0 for g in got),
              " ".join(f"{a}/{b}/{y}" for a, b, y in got))
    lua('for i = 1, 3 do coop8_pausemenu_back() end return 1'); time.sleep(1)
finally:
    lua('for i = 1, 3 do coop8_pausemenu_back() end PMT = nil if bot and bot.unpause then bot.unpause.on = true end return 1')
print(f"TPS {sum(rows)}/{len(rows)}")
