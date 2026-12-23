"""t_put_away.py (dev test, live, both games in play side by side with enemies out near them): A's game puts its enemies near it away
(requestSuspend, what the game does by itself when the player leaves the place) while B's still runs them. They have to come back
in A and follow B's; one far from A's player stays away.
    python -I t_put_away.py [asis]      asis: nothing is put away first (they already are)
"""
import sys, time, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import v8bots  # noqa: E402

NEAR = """
local function pos(go) return go:call("get_Transform"):call("get_Position") end
local me, o = pos(%s), {}
for id, l in pairs(coop8_enemies.live or {}) do pcall(function()
    local inst = l.info:call("get_spawnInstance")
    local t = coop8_enemies.tracked[id]
    if inst and t and not t.dead and inst:call("get_UpdateSelf") and not coop8_enemies_story_char(id) then
        local p = pos(inst)
        local d = ((p.x - me.x) ^ 2 + (p.y - me.y) ^ 2 + (p.z - me.z) ^ 2) ^ 0.5
        o[#o + 1] = id .. "=" .. string.format("%%.1f", d) .. "=" .. (coop8_enemies.puppets[id] and "copy" or "run")
    end
end) end
return table.concat(o, ";")
""" % 'sdk.get_managed_singleton("app.PropsManager"):call("get_Player")'
AWAY = "local n = 0 for id in string.gmatch('%s', '[^;]+') do local l = coop8_enemies.live[id] if l and pcall(l.info.call, l.info, 'requestSuspend', nil) then n = n + 1 end end return n"


def near(c):
    r = str(v8bots.lua(c, NEAR, 15)[1]).strip()
    return {p.split("=")[0]: (float(p.split("=")[1]), p.split("=")[2]) for p in r.split(";") if p.count("=") == 2}


def main():
    b = {i: v for i, v in near("B").items() if v[0] < 25}
    if not b:
        print("== SKIP no enemy near B"); return 0
    if "asis" not in sys.argv:
        ids = [i for i in b if i in near("A")]
        print("put away in A:", v8bots.lua("A", AWAY % ";".join(ids), 15)[1], "of", len(ids))
        time.sleep(1.0)
        left = [i for i in ids if i in near("A")]
        print("still with a body 1 s on:", left)
        b = {i: b[i] for i in ids}
    t0, a = time.time(), {}
    while time.time() - t0 < 25:
        a = near("A")
        if all(i in a for i in b):
            break
        time.sleep(0.5)
    took = time.time() - t0
    time.sleep(1.5)
    a, now_b = near("A"), near("B")
    missing = [i for i in b if i not in a and i in now_b]
    both = [i for i in b if i in a and i in now_b and a[i][1] == now_b[i][1]]
    print(("PASS" if not missing else "FAIL") + f" back in A {took:.1f} s: {len(b) - len(missing)} of {len(b)}; missing {missing}")
    print(("PASS" if not both else "FAIL") + f" one game runs each: A {a}, B {now_b}")
    print("== " + ("PASS" if not missing and not both else "FAIL"))
    return 1 if missing or both else 0


if __name__ == "__main__":
    sys.exit(main())
