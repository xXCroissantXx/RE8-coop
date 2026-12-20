"""t_gsuccess.py (dev only, playtest 2026-12-19: "in the lantern puzzle ... it didn't show the fire when the other person
lit it"). A lit fire point (sm80_196_FirePoint_00_Ignition2) is a prop's PropsConfigure status GimmickSuccess going
0 -> 1; only the world check shared it, 10+ s later and never while a player stood near. Now each game sends its own
props' successes at once ("gsuccess <id>") and takes the friend's forward only.
    1. the sender's rule on both bots (coop8_gimmicks_success_send)
    2. a prop's success on bot A (PropsSuccessGimmickSet, as the game's own) reaches bot B within 3 s

    python -I t_gsuccess.py
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402

RULE = '''
if not coop8_gimmicks_success_send then return "FAIL no coop8_gimmicks_success_send" end
local cases = { { false, true, false, true, true }, { nil, true, false, true, false }, { true, true, false, true, false },
  { false, true, true, true, false }, { false, true, false, false, false }, { false, false, false, true, false } }
for i, c in ipairs(cases) do
  if (coop8_gimmicks_success_send(c[1], c[2], c[3], c[4]) == true) ~= c[5] then return "FAIL case " .. i end
end
return "PASS"
'''
PICK = '''
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local out = {}
for _, c in ipairs(coop8_elements(scene:call("findComponents(System.Type)", sdk.typeof("app.PropsConfigure")))) do
  local go = c:call("get_GameObject")
  local nm = go:call("get_Name")
  local st = c:call("get_status")
  if nm:match("^sm%d+_") and st and not go:call("getComponent(System.Type)", sdk.typeof("app.PropsBreakItemBoxParam")) then
    local p = go:call("get_Transform"):call("get_Position")
    out[#out + 1] = string.format("%s@%.1f,%.1f,%.1f=%s", nm, p.x, p.y, p.z, tostring(st:get_field("GimmickSuccess")))
  end
end
return table.concat(out, ";")
'''
SET = '''
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
for _, c in ipairs(coop8_elements(scene:call("findComponents(System.Type)", sdk.typeof("app.PropsConfigure")))) do
  local go = c:call("get_GameObject")
  local p = go:call("get_Transform"):call("get_Position")
  if string.format("%s@%.1f,%.1f,%.1f", go:call("get_Name"), p.x, p.y, p.z) == ID then
    if WRITE then c:call("get_order"):call("PropsSuccessGimmickSet", true) end
    return tostring(c:call("get_status"):get_field("GimmickSuccess"))
  end
end
return "missing"
'''


def main():
    for c in "AB":
        r = v8bots.lua(c, RULE, 10)[1]
        if not r.startswith("PASS"):
            print(f"FAIL rule on {c}: {r}")
            return 1
    a = dict(x.rsplit("=", 1) for x in v8bots.lua("A", PICK, 15)[1].split(";") if "=" in x)
    b = dict(x.rsplit("=", 1) for x in v8bots.lua("B", PICK, 15)[1].split(";") if "=" in x)
    both = [k for k in a if a[k] == "false" and b.get(k) == "false"]
    if not both:
        print("SKIP: no unlit prop loaded in both games")
        return 0
    pid = None
    for k in [k for k in both if "@0.0,0.0,0.0" not in k][:6]:          # (a container at the origin ignores it)
        v8bots.lua("A", f'ID="{k}" WRITE=true ' + SET, 10)
        time.sleep(1.0)                    # (the game's call takes a frame or so: read at once, it still said unlit)
        if v8bots.lua("A", f'ID="{k}" WRITE=false ' + SET, 10)[1] == "true":
            pid = k
            break
    if not pid:
        print("PASS rule cases on both; SKIP the live part: no unlit prop here takes PropsSuccessGimmickSet")
        return 0
    for i in range(6):                     # (A looks once a second; B takes it as it lands)
        time.sleep(0.5)
        if v8bots.lua("B", f'ID="{pid}" WRITE=false ' + SET, 10)[1] == "true":
            print(f"PASS rule cases on both; {pid} lit on A reached B in {0.5 * (i + 1):.1f} s")
            return 0
    print(f"FAIL {pid} lit on A, still {v8bots.lua('B', f'ID=\"{pid}\" WRITE=false ' + SET, 10)[1]} on B after 3 s")
    return 1


if __name__ == "__main__":
    sys.exit(main())
