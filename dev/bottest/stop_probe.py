"""stop_probe.py (dev tool, one bot in play, no keys): how the player stops from a sprint or a walk, frame by frame: how long, how far, which clip,
and how far a foot that is on the ground slides meanwhile.
    python -I -X utf8 stop_probe.py B sprint|walk X Y Z HEADING [hold s] [setup lua]"""
import math, os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import v8bots  # noqa: E402


def lua(c, code, t=20): return str(v8bots.lua(c, code, t)[1]).strip()
def read(n): return open(os.path.join(HERE, n), encoding="utf-8-sig").read()


def run(c, gait, x, y, z, h, hold=2.5, setup=""):
    lua(c, read("bot_prelude.lua"), 30)
    if lua(c, "return tostring(BOT_WALK ~= nil and BOT_WALK2_HOOKED == true)") != "true": lua(c, read("snip/bot_walk.lua"), 30)
    if setup: print("setup:", lua(c, setup))
    lua(c, f"BOT_WALK.follow2 = false BOT_WALK.on = false LOOKAT_AT3 = nil LOOKAT_AT = nil B.god_on() return B.warp({x}, {y}, {z})")
    fps = lua(c, "local ok, v = pcall(function() return sdk.find_type_definition('app.UtilApp'):get_method('isTPSGameMode'):call(nil) end) return tostring(v)") != "true"
    if fps:      # (first person's camera is turned as pace_keys.py does it)
        th = math.radians(h)
        lua(c, f"LOOKAT_TURNED = nil LOOKAT = {{ {x + 40 * math.sin(th)}, {y + 1.5}, {z + 40 * math.cos(th)} }} LOOKAT_STOP = false return 1"); lua(c, read("snip/_lookat.lua"))
    time.sleep(1.2)
    said = lua(c, f"STOP_HOLD, STOP_HEADING, STOP_RUN = {hold}, {h}, {'true' if gait == 'sprint' else 'false'} " + read("snip/stop_rec.lua"))
    if "recording" not in said: print(said); return None
    time.sleep(hold + 4.2)
    rows = [[float(v) for v in r.split(",")] for r in lua(c, "return table.concat(STOP.rows, ';')", 30).split(";") if r.count(",") == 14]
    err, clips = lua(c, "return tostring(STOP.err)"), lua(c, "local o = {} for k, v in pairs(STOP.clips) do o[#o + 1] = k .. '=' .. v end return table.concat(o, ' | ')")
    lua(c, f"LOOKAT_STOP = true LOOKAT_AT3 = nil return B.warp({x}, {y}, {z})")      # (off the lane: the other player would run into it)
    if len(rows) < 40: print("only", len(rows), "frames", said, err); return None
    rel = next(i for i in range(1, len(rows)) if rows[i - 1][1] == 1 and rows[i][1] == 0)
    xy = lambda i: (rows[i][2], rows[i][3]); d = lambda a, b: math.hypot(a[0] - b[0], a[1] - b[1])
    def speed(i, w=0.1):
        j = i
        while j > 0 and rows[i][0] - rows[j][0] < w: j -= 1
        return d(xy(i), xy(j)) / max(1e-6, rows[i][0] - rows[j][0])
    top = sorted(speed(i) for i in range(rel - 40, rel))[20]
    end = next((i for i in range(rel + 3, len(rows)) if speed(i) < 0.05), len(rows) - 1)
    slide = [0.0, 0.0]       # (a foot no higher than at rest + 3 cm, moving over the ground)
    rest = [rows[-1][13], rows[-1][14]]
    for i in range(rel + 1, len(rows)):
        for f in (0, 1):
            if rows[i][13 + f] < rest[f] + 0.03 and rows[i - 1][13 + f] < rest[f] + 0.03:
                slide[f] += math.hypot(rows[i][9 + 2 * f] - rows[i - 1][9 + 2 * f], rows[i][10 + 2 * f] - rows[i - 1][10 + 2 * f])
    r = {"top": top, "stop_s": rows[end][0] - rows[rel][0], "stop_m": d(xy(rel), xy(len(rows) - 1)), "slide": slide, "rows": rows, "rel": rel}
    print(f"{c} {gait}: top {top:.2f} m/s, after letting go {r['stop_s']:.2f} s / {r['stop_m']:.2f} m, feet slid {slide[0]:.2f} / {slide[1]:.2f} m, {len(rows)} frames, err {err}")
    b, e = xy(max(0, rel - 60)), xy(rel); print(f"   way {math.degrees(math.atan2(e[0]-b[0], e[1]-b[1])):.0f} deg, from {rows[0][2]:.1f},{rows[0][3]:.1f} to {rows[-1][2]:.1f},{rows[-1][3]:.1f}")
    last = None
    for i in range(rel - 1, len(rows)):
        k = (rows[i][4], rows[i][5])
        if k != last: print(f"   {rows[i][0] - rows[rel][0]:+.2f} s  {d(xy(rel), xy(i)):.2f} m  {speed(i):.2f} m/s  clip {k[0]:.0f}:{k[1]:.0f} frame {rows[i][6]:.0f}/{rows[i][7]:.0f}"); last = k
    print("   clips:", clips)
    return r


if __name__ == "__main__":
    a = sys.argv[1:]
    run(a[0], a[1], *(float(v) for v in a[2:6]), hold=float(a[6]) if len(a) > 6 else 2.5, setup=a[7] if len(a) > 7 else "")
