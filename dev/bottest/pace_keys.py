"""pace_keys.py (dev tool, one bot, real keys): how a player moves in this copy's view - top speed, how quickly it gets
there, how far it goes in the first second, how long and how far it takes to stop (owner 2026-12-21: "make sure the
player speed is matched no matter what view model they use"). The bot is put at a spot, its camera turned along a
heading, and a real W (or W + Shift) is held in its window (botkeys.py: waits until the owner has been idle).

    python -I pace_keys.py B walk  X Y Z HEADING [SECS]     heading in degrees: 0 = +z, 90 = +x
    python -I pace_keys.py B sprint X Y Z HEADING [SECS]
Prints one line: view, gait, top m/s, s to 95% of it, m in the first second, s and m to stop, m in all; "BLOCKED" when
the pace fell under half of the top while the key was still down (something in the way: try another heading)."""
import math, os, statistics, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402


def lua(c, code, t=20):
    ok, r = v8bots.lua(c, code, t)
    return str(r).strip()


def snip(name):
    with open(os.path.join(HERE, "snip", name), encoding="utf-8") as f:
        return f.read()


def measure(rows, hold):
    """rows: [(t, x, z)]. Speeds over a 0.1 s window."""
    ts = [r[0] for r in rows]
    def at(t):
        # the place at t (linear between frames)
        import bisect
        i = bisect.bisect_left(ts, t)
        if i <= 0: return rows[0][1], rows[0][2]
        if i >= len(rows): return rows[-1][1], rows[-1][2]
        a, b = rows[i - 1], rows[i]
        k = (t - a[0]) / max(1e-6, b[0] - a[0])
        return a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k
    W = 0.1
    grid = [ts[0] + W + i * 0.02 for i in range(int((ts[-1] - ts[0] - W) / 0.02))]
    sp = []
    for t in grid:
        (x0, z0), (x1, z1) = at(t - W), at(t)
        sp.append((t, math.hypot(x1 - x0, z1 - z0) / W))
    moving = [t for t, v in sp if v > 0.2]
    if not moving:
        return None
    t_first = moving[0] - W
    mid = [v for t, v in sp if t_first + 1.2 <= t <= t_first + hold - 0.4]
    top = statistics.median(mid) if mid else 0.0
    t95 = next((t for t, v in sp if t > t_first and v >= 0.95 * top), None)
    (xa, za), (xb, zb) = at(t_first), at(t_first + 1.0)
    d1 = math.hypot(xb - xa, zb - za)
    t_rel = max((t for t, v in sp if v >= 0.9 * top), default=None)
    t_stop = next((t for t, v in sp if t_rel is not None and t > t_rel and v < 0.1), None)
    stop_s = stop_m = None
    if t_rel is not None and t_stop is not None:
        (xr, zr), (xs, zs) = at(t_rel), at(t_stop)
        stop_s, stop_m = t_stop - t_rel, math.hypot(xs - xr, zs - zr)
    (xe, ze) = at(ts[-1])
    blocked = any(v < 0.5 * top for t, v in sp if t_first + 1.2 <= t <= t_first + hold - 0.4)
    return {"top": top, "rise": None if t95 is None else t95 - W / 2 - t_first, "d1": d1, "stop_s": stop_s, "stop_m": stop_m,
            "all": math.hypot(xe - xa, ze - za), "blocked": blocked,
            "at_pace": None if t_rel is None else t_rel - t_first, "moving": (moving[-1] - t_first) if moving else None}


MAX_IDLE_WAIT = float(os.environ.get("PACE_IDLE_WAIT", "600"))


def run(c, gait, x, y, z, heading, hold=3.0):
    th = math.radians(heading)
    far = (x + 40 * math.sin(th), y + 1.5, z + 40 * math.cos(th))
    with open(os.path.join(HERE, "bot_prelude.lua"), encoding="utf-8") as f:
        lua(c, f.read().lstrip("\ufeff"), 30)
    lua(c, f"if BOT_WALK then BOT_WALK.follow2 = false BOT_WALK.target = nil BOT_WALK.on = false end LOOKAT_TURNED = nil "
           f"B.god_on() B.warp({x}, {y}, {z}) LOOKAT = {{ {far[0]}, {far[1]}, {far[2]} }} LOOKAT_STOP = false return 1")
    lua(c, snip("_lookat.lua"))
    time.sleep(2.0)
    # botkeys waits until the owner has been idle; the recorder must not run out meanwhile (2026-12-21: every run after
    # the first read "never moved" - the owner had come back to the PC, the keys went out after the 6 s recording)
    import start_pair
    t_wait = time.time()
    while start_pair.idle_seconds() < start_pair.IDLE_NEEDED + 3:
        if time.time() - t_wait > MAX_IDLE_WAIT:
            print(f"{c} {gait}: the owner is at the PC (idle {start_pair.idle_seconds():.0f} s after {MAX_IDLE_WAIT:.0f} s of waiting): not measured")
            return None
        time.sleep(2.0)
    lua(c, f"PACE_SECS = {hold + 8.0} " + snip("pace_rec.lua"))
    keys = "w+shift" if gait == "sprint" else "w"
    r = subprocess.run([sys.executable, "-I", os.path.join(HERE, "botkeys.py"), c, "seq", "wait:0.6", f"hold:{keys}:{hold}", "wait:1.6"],
                       capture_output=True, text=True, timeout=3 * 3600)
    time.sleep(1.5)
    view = lua(c, "LOOKAT_STOP = true return tostring(PACE and PACE.view)")
    raw = lua(c, "return table.concat(PACE.rows, ';')", 30)
    rows = []
    for part in raw.split(";"):
        try:
            t, px, pz = (float(v) for v in part.split(","))
            rows.append((t, px, pz))
        except ValueError:
            pass
    if len(rows) < 50:
        print(f"{c} {view} {gait}: only {len(rows)} frames recorded ({(r.stdout or '')[-80:].strip()})")
        return None
    m = measure(rows, hold)
    if not m:
        print(f"{c} {view} {gait}: never moved ({(r.stdout or '')[-80:].strip()})")
        return None
    f = lambda v, n=2: "-" if v is None else f"{v:.{n}f}"
    print(f"{c} {view} {gait} heading {heading:.0f}: top {m['top']:.2f} m/s, {f(m['rise'])} s to 95%, {m['d1']:.2f} m in the first second, "
          f"stop {f(m['stop_s'])} s / {f(m['stop_m'])} m, {m['all']:.2f} m in all, at pace till {f(m['at_pace'])} s, moving till {f(m['moving'])} s, {len(rows)} frames"
          + (" BLOCKED" if m["blocked"] else ""), flush=True)
    m["view"] = view
    return m


if __name__ == "__main__":
    a = sys.argv[1:]
    run(a[0], a[1], float(a[2]), float(a[3]), float(a[4]), float(a[5]), float(a[6]) if len(a) > 6 else 3.0)
