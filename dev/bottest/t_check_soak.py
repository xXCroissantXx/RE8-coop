"""t_check_soak.py (dev test, two bots, slot 3): the world check over a long walk. Both bots go round the village
(each its own round of stops, 20 s a stop, followers off) for MINUTES (default 10); at each stop a bot presses up to
two doors / drawers within 4 m the game's way (InteractNormal.OnSuccessInteract with its player; never a typewriter,
merchant, item or save point). At the end both logs' [coop8_check] lines since the start are read.
PASS when: no record was fixed 3 times in a minute ("left ... fixed 3 times"), no check errors (CK.errors and
"[coop8_check] ... error" lines), the census's reading frames (markers, stored records) cost 0.3 ms or less on
average, its scene-search frames (one per kind, the story, the census end, the fix pass: ~8 a census) 3 ms or less on average,
at most one frame over 10 ms in 5 minutes (os.clock is wall time in 1 ms steps: averages are the measure, a lone
long frame may be the game's or the system's), and check traffic under 20 KB/min a bot. "left ... only part of it
takes here" (the friend's value steady, the fix taking in part) is a report, not a fight.
Changes the bots' world: load slot 3 again afterwards.

    python -I t_check_soak.py [minutes] > results/check_soak.txt
"""
import os, re, shutil, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
from t_snap_split import lua, linked  # noqa: E402

STOPS = [(26.75, -34.33, 92.45), (40.4, -37.7, 120.2), (38.8, -40.2, 128.0), (52.1, -39.9, 134.5), (55.5, -34.4, 128.5),
         (6.4, -41.2, 131.1), (1.9, -33.4, 49.4), (14.6, -28.1, 17.0), (1.9, -33.4, 49.4), (26.75, -34.33, 92.45),
         (88.4, -26.8, 119.0), (91.4, -27.0, 114.8), (55.5, -34.4, 128.5)]
PRESS_LUA = r"""
local pm = sdk.get_managed_singleton("app.PropsManager")
local pl = pm:get_field("<Player>k__BackingField")
local me = pl:call("get_Transform"):call("get_Position")
local s = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local arr = s:call("findComponents(System.Type)", sdk.typeof("app.InteractNormal"))
local m = sdk.find_type_definition("app.InteractNormal"):get_method("OnSuccessInteract(via.GameObject)")
local done = {}
for i = 0, (arr and arr:call("get_Length") or 0) - 1 do
  if #done >= 2 then break end
  local c = arr:call("Get", i)
  local go = c and c:call("get_GameObject")
  local root = go and go:call("get_Transform"):call("get_Root")
  local rgo = root and root:call("get_GameObject")
  local name = tostring(rgo and rgo:call("get_Name") or "")
  local p = go and go:call("get_Transform"):call("get_Position")
  local low = name:lower()
  if p and (p.x - me.x) ^ 2 + (p.z - me.z) ^ 2 < 16 and math.abs(p.y - me.y) < 3
     and (low:find("door") or low:find("drawer") or low:find("cabinet") or low:find("closet") or low:find("locker") or low:find("chest"))
     and not (low:find("save") or low:find("typewriter") or low:find("merchant") or low:find("item") or low:find("duke")) then
    if pcall(m.call, m, c, pl) then done[#done + 1] = name end
  end
end
return #done .. " " .. table.concat(done, ",")
"""
CK_LUA = ("local c = coop8_check local p = c.cost_ph or {} local r, s = {0, 0}, {0, 0} "
          "for k, v in pairs(p) do local t = (k == '3' or k == 'f') and s or r t[1], t[2] = t[1] + v[1], t[2] + v[2] end "
          "return string.format('%d %d %.3f %d %.3f %d %.1f %d', c.bytes_out, c.errors, r[1], r[2], s[1], s[2], c.worst_soak or 0, c.over10 or 0)")
LEFT = re.compile(r"\[coop8_check\] left .*fixed 3 times")
ERR = re.compile(r"\[coop8_check\] .*error")
FIXED = re.compile(r"\[coop8_check\] fixed ")


def log_lines(c, since_size):
    src = os.path.join(v8bots.COPIES[c], "re2_framework_log.txt")
    dst = os.path.join(HERE, "results", "soak_log_%s.txt" % c)
    shutil.copy(src, dst)
    with open(dst, encoding="utf-8", errors="replace") as f:
        f.seek(since_size)
        return f.read().splitlines()


def ck(c):
    r = lua(c, CK_LUA).split()
    return [float(x) for x in r] if len(r) == 8 else None


def main():
    minutes = float(sys.argv[1]) if len(sys.argv) > 1 else 10.0
    for c in "AB":
        if not linked(c):
            print("SKIP %s doesn't see its friend: start both and link them first" % c)
            return 2
    os.makedirs(os.path.join(HERE, "results"), exist_ok=True)
    sizes = {c: os.path.getsize(os.path.join(v8bots.COPIES[c], "re2_framework_log.txt")) for c in "AB"}
    for c in "AB":
        lua(c, "if BOT_WALK then BOT_WALK.follow2 = false end coop8_check.cost_ph, coop8_check.worst_soak, coop8_check.bytes_by, coop8_check.over10 = {}, 0, {}, 0 return 1")
    start = {c: ck(c) for c in "AB"}
    t0, i, presses = time.time(), 0, {"A": 0, "B": 0}
    try:
        while time.time() - t0 < minutes * 60:
            for c, k in (("A", i), ("B", i + len(STOPS) // 2)):
                x, y, z = STOPS[k % len(STOPS)]
                lua(c, "return tostring(B.warp(%f, %f, %f))" % (x + (0.8 if c == "B" else 0.0), y, z))
            time.sleep(8)
            for c in "AB":
                r = lua(c, PRESS_LUA)
                presses[c] += int(r.split()[0]) if r[:1].isdigit() else 0
                print("%4.0f s %s stop %d: pressed %s" % (time.time() - t0, c, i, r), flush=True)
            time.sleep(12)
            i += 1
    finally:
        for c in "AB":
            lua(c, "if BOT_WALK then BOT_WALK.follow2 = true end return 1")
    mins = (time.time() - t0) / 60.0
    bad = []
    for c in "AB":
        end = ck(c)
        lines = log_lines(c, sizes[c])
        left = [l for l in lines if LEFT.search(l)]
        errs = [l for l in lines if ERR.search(l)]
        fixed = sum(1 for l in lines if FIXED.search(l))
        if not (start[c] and end):
            bad.append("%s: no check state" % c)
            continue
        kb = (end[0] - start[c][0]) / 1024.0 / mins
        mean = end[2] / end[3] if end[3] else 0.0
        smean = end[4] / end[5] if end[5] else 0.0
        print("%s: %d presses, %d fixed, %d left (fight), %d error lines, CK.errors +%d, reading frames %.3f ms (%d), "
              "search frames %.2f ms (%d), worst %.1f ms, %d over 10 ms, %.1f KB/min"
              % (c, presses[c], fixed, len(left), len(errs), end[1] - start[c][1], mean, end[3], smean, end[5], end[6], end[7], kb))
        print("   by kind (bytes):", lua(c, "local t = {} for k, v in pairs(coop8_check.bytes_by or {}) do t[#t+1] = k .. '=' .. v end table.sort(t) return table.concat(t, ' ')"))
        for l in left[:5]:
            print("   ", l[l.find("[coop8_check]"):][:200])
        if left:
            bad.append("%s fixed %d records 3 times" % (c, len(left)))
        if errs or end[1] > start[c][1]:
            bad.append("%s check errors" % c)
        if mean > 0.3 or smean > 3.0 or end[7] > max(1, mins / 5.0):
            bad.append("%s census frames %.3f / %.2f ms, %d over 10 ms" % (c, mean, smean, end[7]))
        if kb >= 20:
            bad.append("%s traffic %.1f KB/min" % (c, kb))
    if bad:
        print("TCK FAIL " + "; ".join(bad))
        return 1
    print("TCK PASS %.0f min, no fights, no errors, census and traffic in budget" % mins)
    return 0


if __name__ == "__main__":
    sys.exit(main())
