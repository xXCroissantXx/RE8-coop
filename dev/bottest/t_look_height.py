"""t_look_height.py (dev only, playtest 2026-12-19: "since heisenberg is taller the animations when interacting with
things like drawers or the tap for the sink didn't look right ... make sure his and every other model are height
matched"). The friend's body plays Ethan's clips on the character's own skeleton; taller ones reached higher (Heisenberg's
right hand 7.8 cm over Ethan's, Chris's 6.7, Rose's 7.9 under). Bot A (third person) takes each character in turn; on
bot B the friend's body must stand as tall as Ethan's (head within 1.5 cm) with its feet where his are (within 1.5 cm).

    python -I t_look_height.py
"""
import os, re, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402

CODE = open(os.path.join(HERE, "snip", "_height.lua"), encoding="utf-8").read()
KEYS = ["ethan", "chris_coat", "chris_gear", "chris_nv", "rose", "heisenberg"]


def measure(key):
    v8bots.lua("A", 'coop8_set_look("%s") return 1' % key, 10)
    for _ in range(25):
        time.sleep(1)
        r = v8bots.lua("B", 'return tostring(coop8_ghost_look_state().built_as).." "..tostring(coop8_ghost_body_state().state)', 10)[1]
        if r.startswith(key) and "ready" in r:
            break
    else:
        return None
    time.sleep(2)
    ok, text = v8bots.lua("B", CODE, 10)
    m = re.search(r"lift=(-?[\d.]+) rooty=(-?[\d.]+).*?\| (.*)", text or "")
    if not m:
        return None
    lift = float(m.group(1))
    j = {k: float(v) for k, v in re.findall(r"(\w+)=(-?[\d.]+)", m.group(3))}
    sc = 1.0
    ok2, s = v8bots.lua("B", "local r = coop8_ghost_body() local v = r and r:call('get_Transform'):call('get_LocalScale') return v and v.y or 1", 10)
    try:
        sc = float(s)
    except (TypeError, ValueError):
        pass
    # heights over the friend's place: the root stands lift over it; joint heights over the root are already scaled
    return {"head": lift + j["Head"], "foot": lift + (j["L_Foot"] + j["R_Foot"]) / 2, "hand": lift + j["R_Hand"], "scale": sc}


def main():
    got = {k: measure(k) for k in KEYS}
    eth = got["ethan"]
    if not eth:
        print("FAIL Ethan's body never built on B")
        return 1
    bad = []
    for k in KEYS:
        g = got[k]
        if not g:
            bad.append(k + ": never built")
            continue
        print(f"{k:11s} scale {g['scale']:.3f} head {g['head']:.3f} foot {g['foot']:.3f} hand {g['hand']:.3f}"
              f"  (vs Ethan: head {g['head'] - eth['head']:+.3f} foot {g['foot'] - eth['foot']:+.3f} hand {g['hand'] - eth['hand']:+.3f})")
        if abs(g["head"] - eth["head"]) > 0.015:
            bad.append(f"{k}: head {g['head'] - eth['head']:+.3f} m from Ethan's")
        if abs(g["foot"] - eth["foot"]) > 0.015:
            bad.append(f"{k}: feet {g['foot'] - eth['foot']:+.3f} m from Ethan's")
    v8bots.lua("A", 'coop8_set_look("heisenberg") return 1', 10)
    print(("FAIL " + "; ".join(bad)) if bad else "PASS every character as tall as Ethan, feet on his ground")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
