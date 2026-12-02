"""While t_ghost_smooth.py walks B round its route, A records B's body (pose_rec.lua, ghost) every frame; then, at each
change of the body's layer-0 clip, the biggest one-frame leg-joint turn in the 3 frames after it.
    python -I walk_legs.py <bottest dir> <tag>"""
import os, subprocess, sys
BT, TAG = sys.argv[1], sys.argv[2]
sys.path.insert(0, BT)
import v8bots  # noqa: E402
import t_jack_smooth as T  # noqa: E402


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


jl = "{" + ",".join("'%s'" % j for j in T.JOINTS) + "}"
lua("A", "POSE_REC_MODE = 'ghost' POSE_REC_JOINTS = %s POSE_REC_SECS = 200 return 1" % jl)
print(lua("A", open(os.path.join(BT, "pose_rec.lua"), encoding="utf-8").read()))
r = subprocess.run([sys.executable, "-I", os.path.join(BT, "t_ghost_smooth.py")], capture_output=True, text=True, timeout=290)
print("\n".join(r.stdout.splitlines()[-8:-6]))
lua("A", "POSE_REC.done = true return 1")
rows, i = [], 1
while True:
    x = lua("A", "local t = {} for k = %d, math.min(%d, #POSE_REC.rows) do t[#t + 1] = POSE_REC.rows[k] end return #POSE_REC.rows .. '#' .. table.concat(t, ';')" % (i, i + 299), 30)
    total, _, body = x.partition("#")
    if body: rows.extend(body.split(";"))
    i += 300
    if not total.isdigit() or i > int(total): break
A = T.parse(rows, len(T.JOINTS))
legs = range(9, 13)
pops = []
for k in range(1, len(A) - 3):
    if A[k]["clip"].split("/")[0] != A[k - 1]["clip"].split("/")[0]:
        worst = 0.0
        for m in range(k, k + 3):
            worst = max(worst, max(T.qangle(A[m - 1]["q"][j], A[m]["q"][j]) for j in legs))
        pops.append((worst, A[k - 1]["clip"].split(":")[1], A[k]["clip"].split(":")[1]))
big = [p for p in pops if p[0] >= 15]
print("%s: %d frames, %d clip changes; leg turn in the frames after a change: median %.1f, worst %.1f; 15+ degrees: %d %s" % (
    TAG, len(A), len(pops), sorted(p[0] for p in pops)[len(pops) // 2] if pops else 0, max(p[0] for p in pops) if pops else 0,
    len(big), " ".join("%s->%s:%.0f" % (a, b, w) for w, a, b in big[:12])))
