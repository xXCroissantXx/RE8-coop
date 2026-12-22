"""t_jack_smooth.py (dev test, two bots): the friend's body moves smoothly through an interaction (owner 2026-12-01:
"only certain animations were choppy or jittery like when he goes under the barbwire and when he opens the closet
doors"). Those are the game's event motion jacks on the player (layer 0 Jacked: the "PlayerControl" jacks under a
prop's InteractEvent - shelves, closets, crawls, gates, levers - ladders, grabs). While one runs, the player's game
streams its pose (coop8_ghost.lua "pose" lines, 15 a second) and the friend's game puts it on the friend's body just
before drawing; around it, the friend's own clips (walking, the arms' weapon pose "wpose") play.
The ACTOR bot starts the interaction of the prop PROP (app.InteractEventAction.startInteract(), the call the game's own
button press ends in) from beside it; the other bot (the viewer) records the actor's body as it draws it, every frame
just before drawing (pose_rec.lua, "ghost"), and the actor records its own body the same way ("self"). The viewer's
frames are compared with the actor's body at the moment the viewer draws (coop8_ghost_render_time, on the actor's
clock, plus a fitted lag). Measured 2026-12-01 on v0.5.5, both ways (first-person actor, third-person viewer and
back): smooth while the stream ran, but the arms jumped 72-89 degrees in one frame when an interaction started and
when it ended (the arms' weapon pose switched off / on at once, the stream put on and taken off at once, the body
held still for 0.1 s after the stream's last pose while the actor's own body went back to standing), and the legs
20-46 degrees at the walking-clip changes after it (blend lengths given as Lua integers: no blend at all). v0.5.6:
worst 7.4 degrees (A acting) / 3.7 (B acting).
ACTION=fall: no interaction - the ACTOR (first person, a knife in hand) is put 3 m up and drops. Its body actions
(dropping 404-407, landing 408 / 414) go out as type-0 "wlegs" while its arms go out with the knife's type 30; the
friend's body switched its one bank type to 0 for the legs and back for the arms, and the arms jumped 83 degrees
(bots 2026-12-01). Same snap check, around the actor's 400-499 layer-0 frames (no stream: no stream checks), and the
friend's body comes into each drop / landing clip with the blend the actor's own game used (frames, curve, mode: "wlegs"
sends them; it took 4 frames, linear, crossfading, and the legs flicked into the drop at 13-22 degrees a frame).
PASS:
  - while the stream is on (joints that turn 0.5 degrees or more in the actor over the same moment):
      stalls (the drawn joint turns under a quarter of the actor's) in at most 10% of them (15 poses a second put on
      as they come: most frames still, then a jump), spikes (over 2.5x the actor's + 1.5 degrees) in at most 3%
  - the hip's place (body place + hip offset): spikes (over 2.5x the actor's step + 2 cm) in at most 3% of frames
  - no snap from 1 s before the interaction to 1.5 s after it: in no frame a drawn joint turns 15 degrees more than
    the actor's own joint over the same moment (stream on or off)
  - the drawn pose is the actor's: the median of the worst joint's angle to the actor's within 20 degrees
  - the drawn body is where the actor's is (playtest 2026-12-05: the friend, in first person, saw the owner looking at
    the cellar's album crouched in the air, sm80_336): while jacked, the drawn hip within 0.15 m of the actor's (the
    median), and within 0.10 m in height

    python -I t_jack_smooth.py                 ACTOR (env, default A) does PROP (env, default the shelf you push
                                               aside, sm83_219_Shelf_00_MoveBreak; it can be pushed back and forth)
    python -I t_jack_smooth.py --dump DIR      analyse A.txt (the viewer's) / B.txt (the actor's) saved by a run with
                                               TJS_DUMP=DIR (E.txt: the friend's body events the viewer got)
    ACTION=fall (env)                          the drop instead of PROP
Load the same save in both bots first, with the prop within 80 m (load_slot.py A 3 / B 3: chapter 2, the village
square, 2026-12-01).
"""
import bisect, math, os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
JOINTS = ["Hip", "Spine_1", "Head", "L_UpperArm", "L_Forearm", "L_Hand", "R_UpperArm", "R_Forearm", "R_Hand",
          "L_Thigh", "L_Shin", "R_Thigh", "R_Shin"]


def qdot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2] + a[3] * b[3]


def qangle(a, b):
    """Degrees between two rotations (0 0 0 0 = missing: 0)."""
    if not any(a) or not any(b): return 0.0
    d = abs(qdot(a, b)) / math.sqrt(qdot(a, a) * qdot(b, b))
    return math.degrees(2 * math.acos(min(1.0, d)))


def qlerp(a, b, k):
    if qdot(a, b) < 0: b = tuple(-x for x in b)
    v = tuple(x + (y - x) * k for x, y in zip(a, b))
    m = math.sqrt(qdot(v, v)) or 1.0
    return tuple(x / m for x in v)


def qrot(q, v):
    """v turned by q = (x, y, z, w)."""
    x, y, z, w = q
    tx, ty, tz = 2 * (y * v[2] - z * v[1]), 2 * (z * v[0] - x * v[2]), 2 * (x * v[1] - y * v[0])
    return (v[0] + w * tx + y * tz - z * ty, v[1] + w * ty + z * tx - x * tz, v[2] + w * tz + x * ty - y * tx)


def parse(rows, nj):
    out = []
    for l in rows:
        f = l.split("|")
        if len(f) != 11: continue
        try:
            root = [float(x) for x in f[6].split()]
            hip = [float(x) for x in f[7].split()]
            q = [float(x) for x in f[8].split()]
            par = [float(x) for x in f[9].split()]
            hw = [float(x) for x in f[10].split()]
            r = dict(t=float(f[0]), fn=float(f[1]), rt=float(f[2]), on=int(f[3]), jk=int(f[4]), clip=f[5])
        except ValueError:
            continue
        if len(root) != 7 or len(hip) != 3 or len(q) != 4 * nj or len(par) != 7 or len(hw) != 3: continue
        r["root"], r["hip"], r["par"], r["hip_joint_w"] = root, hip, par, tuple(hw)
        r["q"] = [tuple(q[i:i + 4]) for i in range(0, 4 * nj, 4)]
        # the hip's place: the body's place, plus the hip's parent joint's offset, plus the hip's offset turned by
        # that parent and the body (the same skeleton in both games, so the two are compared like for like)
        rp, rq = root[:3], tuple(root[3:])
        pp, pq = par[:3], tuple(par[3:])
        inner = qrot(pq, hip)
        h = qrot(rq, (pp[0] + inner[0], pp[1] + inner[1], pp[2] + inner[2]))
        r["hipw"] = (rp[0] + h[0], rp[1] + h[1], rp[2] + h[2])
        out.append(r)
    return out


class Track:
    """B's rows on B's clock, read at any moment (rotations blended)."""
    def __init__(self, rows):
        self.rows, self.ts = rows, [r["t"] for r in rows]

    def at(self, t):
        i = bisect.bisect_left(self.ts, t)
        if i <= 0: return self.rows[0]["q"], self.rows[0]["hipw"]
        if i >= len(self.rows): return self.rows[-1]["q"], self.rows[-1]["hipw"]
        a, b = self.rows[i - 1], self.rows[i]
        k = (t - a["t"]) / ((b["t"] - a["t"]) or 1)
        q = [qlerp(x, y, k) for x, y in zip(a["q"], b["q"])]
        h = tuple(x + (y - x) * k for x, y in zip(a["hipw"], b["hipw"]))
        return q, h


def dist(a, b): return math.sqrt(sum((x - y) ** 2 for x, y in zip(a, b)))


def clip_id(r):
    """The layer-0 clip id of a row ("bank:clip:type/arms"), -1 if unreadable."""
    try: return int(r["clip"].split(":")[1])
    except (IndexError, ValueError): return -1


def action_times(rows, action):
    """The actor's own frames that are the action: jacked (an interaction), or a drop / landing clip (fall)."""
    if action == "fall": return [r["t"] for r in rows if 400 <= clip_id(r) < 500]
    return [r["t"] for r in rows if r["jk"] == 1]


SNAP_DEG = 15.0


def analyse(A, Bt, verbose=True, action="jack", stall=False):
    """A: the viewer's rows (the actor's body as drawn); Bt: Track of the actor's own rows. Returns (rows of
    (name, ok), summary text). stall: also the worst joint's angle to the actor's while it is jacked (95th
    percentile), for runs with the snapshots held back (STALL)."""
    on = [r for r in A if r["on"] == 1 and r["rt"] > 0]
    if action == "jack" and len(on) < 30:
        return [("the viewer drew 30+ frames with the pose stream on (%d)" % len(on), False)], ""
    jks = action_times(Bt.rows, action)
    if not jks:
        what = "dropped or landed (layer 0 400-499)" if action == "fall" else "was jacked (layer 0)"
        return [("the actor %s in its own frames" % what, False)], ""
    win = (jks[0] - 1.0, jks[-1] + 1.5)
    # the lag that best matches A's drawn pose to B's (A's estimate of B's clock is off by the link's least delay);
    # with no stream (fall) the drawn body plays its own clips, not the actor's pose: no lag to fit
    best = (0.0, 0.0)
    for L in ([x * 0.01 for x in range(-30, 31)] if on else []):
        errs = sorted(max(qangle(qa, qb) for qa, qb in zip(r["q"], Bt.at(r["rt"] - L)[0])) for r in on)
        m = errs[len(errs) // 2]
        if best == (0.0, 0.0) or m < best[1]: best = (L, m)
    L, med = best
    pairs = moving = stalls = spikes = 0
    hip_frames = hip_spikes = 0
    # The actor's own teleports (its root over 0.5 m in a frame): the drawn body follows them over a few frames, which
    # isn't what this measures. A bot warped beside the prop before the interaction is put back where it stood before
    # the warp when the interaction ends (2026-12-01: 3.4 m at the shelf's end), which a player who walks up doesn't
    # get. Frames from just before one to 0.4 s after are left out of the hip check (and said).
    tele = [b["t"] for a, b in zip(Bt.rows, Bt.rows[1:]) if dist(a["root"][:3], b["root"][:3]) > 0.5]
    tele_skipped = 0
    eg = []
    snaps, worst_snap, win_frames = [], (0.0, "", 0.0), 0
    for i in range(1, len(A)):
        a0, a1 = A[i - 1], A[i]
        if a1["rt"] <= 0 or a0["rt"] <= 0 or a1["t"] - a0["t"] > 0.1: continue
        qb0, hb0 = Bt.at(a0["rt"] - L)
        qb1, hb1 = Bt.at(a1["rt"] - L)
        da = [qangle(x, y) for x, y in zip(a0["q"], a1["q"])]
        db = [qangle(x, y) for x, y in zip(qb0, qb1)]
        if win[0] <= a1["rt"] - L <= win[1]:
            # around the interaction, stream on or off: no drawn joint turns much more than the actor's in a frame
            win_frames += 1
            j = max(range(len(da)), key=lambda k: da[k] - db[k])
            ex = da[j] - db[j]
            if ex > worst_snap[0]: worst_snap = (ex, JOINTS[j], a1["t"] - A[0]["t"])
            if ex >= SNAP_DEG:
                snaps.append((a1["t"] - A[0]["t"], ex, JOINTS[j], a1["on"]))
        if a0["on"] != a1["on"] or a1["on"] != 1: continue
        for j in range(len(da)):
            pairs += 1
            if db[j] < 0.5: continue
            moving += 1
            if da[j] < 0.25 * db[j]:
                stalls += 1
            elif da[j] > 2.5 * db[j] + 1.5:
                spikes += 1
                if len(eg) < 6: eg.append("spike %s %.1f deg (B %.1f) at t%.2f" % (JOINTS[j], da[j], db[j], a1["t"] - A[0]["t"]))
        sa, sb = dist(a0["hipw"], a1["hipw"]), dist(hb0, hb1)
        if any(tt - 0.05 <= a1["rt"] - L <= tt + 0.4 for tt in tele):
            tele_skipped += 1
            continue
        hip_frames += 1
        if sa > 2.5 * sb + 0.02:
            hip_spikes += 1
            if len(eg) < 10: eg.append("hip step %.3f m (B %.3f) at t%.2f" % (sa, sb, a1["t"] - A[0]["t"]))
    text = ("lag %.2f s; worst-joint angle to the actor's: median %.1f deg | joint-frames moving %d of %d: stalls %d "
            "(%.1f%%), spikes %d (%.1f%%) | hip: %d frames, %d spikes | around the interaction: %d frames, worst %.1f deg "
            "more than the actor's (%s at t%.2f)") % (
        L, med, moving, pairs, stalls, 100.0 * stalls / max(1, moving), spikes, 100.0 * spikes / max(1, moving),
        hip_frames, hip_spikes, win_frames, worst_snap[0], worst_snap[1], worst_snap[2])
    if verbose:
        print(text)
        if tele: print("   the actor teleported %d time(s) (root over 0.5 m in a frame): %d frames after left out of the hip "
                       "check" % (len(tele), tele_skipped))
        for s in snaps[:8]: print("   snap %.1f deg (%s) at t%.2f, stream %s" % (s[1], s[2], s[0], "on" if s[3] == 1 else "off"))
        for e in eg: print("   " + e)
    if action == "fall":
        return [("the viewer drew 60+ frames around the drop and landing (%d)" % win_frames, win_frames >= 60),
                ("no snap around the drop and landing: no frame %.0f degrees over the actor's (%d; worst %.1f)" % (
                    SNAP_DEG, len(snaps), worst_snap[0]), win_frames >= 60 and not snaps)], text
    jack_err = sorted(max(qangle(qa, qb) for qa, qb in zip(r["q"], Bt.at(r["rt"] - L)[0]))
                      for r in A if r["rt"] > 0 and jks[0] <= r["rt"] - L <= jks[-1])
    p95 = jack_err[int(len(jack_err) * 0.95)] if jack_err else 180.0
    if verbose: print("while jacked: %d frames, worst-joint angle to the actor's p50 %.1f p95 %.1f max %.1f" % (
        len(jack_err), jack_err[len(jack_err) // 2] if jack_err else 0, p95, jack_err[-1] if jack_err else 0))
    # where the drawn hip is against the actor's, while jacked
    hip_d, hip_dy = [], []
    for r in A:
        if r["rt"] > 0 and jks[0] <= r["rt"] - L <= jks[-1]:
            hb = Bt.at(r["rt"] - L)[1]
            hip_d.append(dist(r["hipw"], hb))
            hip_dy.append(abs(r["hipw"][1] - hb[1]))
    hip_d.sort(); hip_dy.sort()
    hip_med = hip_d[len(hip_d) // 2] if hip_d else 99.0
    hip_med_dy = hip_dy[len(hip_dy) // 2] if hip_dy else 99.0
    if verbose: print("while jacked: the drawn hip from the actor's: median %.3f m (height %.3f m), p95 %.3f m" % (
        hip_med, hip_med_dy, hip_d[int(len(hip_d) * 0.95)] if hip_d else 99.0))
    rows = [("the viewer drew 30+ frames with the pose stream on (%d)" % len(on), True),
            ("the actor's joints moved in 100+ joint-frames (%d)" % moving, moving >= 100),
            ("stalls in at most 10%% (%.1f%%)" % (100.0 * stalls / max(1, moving)), stalls <= 0.10 * max(1, moving)),
            ("spikes in at most 3%% (%.1f%%)" % (100.0 * spikes / max(1, moving)), spikes <= 0.03 * max(1, moving)),
            ("hip place spikes in at most 3%% of frames (%d of %d)" % (hip_spikes, hip_frames), hip_spikes <= 0.03 * max(1, hip_frames)),
            ("no snap around the interaction: no frame %.0f degrees over the actor's (%d; worst %.1f)" % (SNAP_DEG, len(snaps), worst_snap[0]),
             win_frames >= 60 and not snaps),
            ("worst joint's angle to the actor's: median within 20 degrees (%.1f)" % med, med <= 20.0),
            ("the drawn hip where the actor's is while jacked: median within 0.15 m (%.3f), height within 0.10 m (%.3f)" % (
                hip_med, hip_med_dy), hip_med <= 0.15 and hip_med_dy <= 0.10)]
    if stall:
        rows.append(("snapshots held back: while jacked, the worst joint's angle to the actor's p95 within %.0f degrees "
                     "(%.1f)" % (STALL_P95, p95), p95 <= STALL_P95))
    return rows, text


def clip_frame(r):
    """A row's layer-0 (bank, clip, frame); (-1, -1, -1.0) if unreadable."""
    try:
        head, fr = r["clip"].split("#")
        b = head.split(":")
        return int(b[0]), int(b[1]), float(fr)
    except (IndexError, ValueError):
        return -1, -1, -1.0


CLIP_STEP_P95, CLIP_SNAP_DEG = 6.0, 20.0


def analyse_clip(A, B):
    """A first-person actor (owner 2026-12-21: "make sure third person animations are always played on the friends body
    even if they are playing in first person"): its game sends no pose, the viewer plays the move's own clip. A: the
    viewer's rows, B: the actor's own. Measured 2026-12-21 (the shelf, clip 5, ch01_1000_Event_Move_Shelf_R_End): the
    viewer's clip within 1.0 frame of the actor's at the drawn moment, worst one-frame joint step 12.8 degrees (with the
    stream: 19.7), and the drawn pose 85 degrees (median, the worst joint) and 0.28 m at the hip from the first-person
    body's own - which is the point: that body is turned for its camera. A third-person actor's own body is the clip's
    (12.5 degrees, 0.02 m without its stream)."""
    on = [r for r in A if r["on"] == 1 and r["rt"] > 0]
    rows = [("a first-person actor sends no pose: frames drawn with the stream on (%d)" % len(on), len(on) == 0)]
    bj = [r for r in B if r["jk"] == 1]
    av = [r for r in A if clip_frame(r)[0] == JACK_BANK]
    if not bj or len(av) < 30:
        rows.append(("the viewer played the borrowed clip in 30+ frames (%d; the actor jacked in %d)" % (len(av), len(bj)), False))
        return rows
    bt = [r["t"] for r in bj]
    diffs = []
    for r in av:
        i = bisect.bisect_left(bt, r["rt"])
        if r["rt"] <= 0 or i <= 0 or i >= len(bj): continue
        a, b = bj[i - 1], bj[i]
        if clip_frame(a)[1] != clip_frame(r)[1] or clip_frame(b)[1] != clip_frame(r)[1]: continue
        k = (r["rt"] - a["t"]) / ((b["t"] - a["t"]) or 1)
        diffs.append(abs(clip_frame(r)[2] - (clip_frame(a)[2] + (clip_frame(b)[2] - clip_frame(a)[2]) * k)))
    diffs.sort()
    p95 = diffs[int(len(diffs) * 0.95)] if diffs else 999.0
    rows.append(("the viewer's clip is in step with the actor's at the drawn moment: within %.0f frames in 95%% of %d "
                 "frames (%.1f; worst %.1f)" % (CLIP_STEP_P95, len(diffs), p95, diffs[-1] if diffs else 999.0),
                 len(diffs) >= 30 and p95 <= CLIP_STEP_P95))
    t0, t1 = av[0]["t"] - 1.0, av[-1]["t"] + 1.5
    win = [r for r in A if t0 <= r["t"] <= t1]
    worst = (0.0, "", 0.0)
    for a, b in zip(win, win[1:]):
        if b["t"] - a["t"] > 0.1: continue                      # (not drawn in between)
        for j, (qa, qb) in enumerate(zip(a["q"], b["q"])):
            g = qangle(qa, qb)
            if g > worst[0]: worst = (g, JOINTS[j], b["t"] - av[0]["t"])
    rows.append(("no snap from 1 s before the move to 1.5 s after: no drawn joint turns over %.0f degrees in a frame "
                 "(worst %.1f, %s at %+.2f s)" % (CLIP_SNAP_DEG, worst[0], worst[1], worst[2]), worst[0] <= CLIP_SNAP_DEG))
    return rows


def report(rows, tag="TJS"):
    for name, ok in rows:
        print(("PASS " if ok else "FAIL ") + name)
    print("%s %d/%d" % (tag, sum(1 for _, ok in rows if ok), len(rows)))
    return 0 if all(ok for _, ok in rows) else 1


def load_dump(d):
    data = {}
    for c in "AB":
        with open(os.path.join(d, c + ".txt"), encoding="utf-8") as fh:
            data[c] = fh.read().split("\n")
    return data


def main_dump(d):
    data = load_dump(d)
    A, Bs = parse(data["A"], len(JOINTS)), parse(data["B"], len(JOINTS))
    print("A %d rows, B %d rows" % (len(A), len(Bs)))
    if len(Bs) < 30:
        print("FAIL too few B rows")
        return 1
    rows, _ = analyse(A, Track(Bs), action=os.environ.get("ACTION", "jack"))
    return report(rows)


FIND_PROP = """local want = '%s'
local p = B.player():call('get_Transform'):call('get_Position')
local best, bd
for _, c in ipairs(B.find_all('app.InteractEventAction')) do
  pcall(function()
    local g = c:call('get_GameObject')
    if g:call('get_Name') ~= want then return end
    local q = g:call('get_Transform'):call('get_Position')
    local d = (q.x - p.x) ^ 2 + (q.y - p.y) ^ 2 + (q.z - p.z) ^ 2
    if d < 80 * 80 and (not bd or d < bd) then best, bd = c, d end
  end)
end
TJS_PROP = best
if not best then return 'none' end
local q = best:call('get_GameObject'):call('get_Transform'):call('get_Position')
return string.format('%%.3f %%.3f %%.3f', q.x, q.y, q.z)"""
JACKED = ("local mo = B.player():call('getComponent(System.Type)', sdk.typeof('via.motion.Motion')) "
          "local l = mo:call('getLayer', 0) return tostring(l:call('get_Jacked'))")
# the friend's body's layer 0 in the viewer: bank, clip, EndFrame, frame (a clip that really plays: EndFrame > 0 and the
# frame moving - a borrowed list gone with a rebuilt body still showed bank 902 and the clip id, 2026-12-01)
GHOST_L0 = ("local g = coop8_ghost_body() if not g then return 'none' end "
            "local l = g:call('getComponent(System.Type)', sdk.typeof('via.motion.Motion')):call('getLayer', 0) "
            "return string.format('%s %s %.2f %.2f', tostring(l:call('get_MotionBankID')), tostring(l:call('get_MotionID')), "
            "l:call('get_EndFrame') or -1, l:call('get_Frame') or -1)")
JACK_BANK = 902
# STALL=<s held>/<every s>: the viewer's snapshot handlers get nothing for <s held> of every <every s>, from 0.6 s
# after the interaction starts. Until v0.5.6 that was what every lost packet did over Steam's legacy P2P: a snapshot
# carrying the pose (~1670 bytes, over its 1200-byte unreliable limit) went reliable, the later ones waited for the
# resend, then came at once and CoopNet kept the newest (review 2026-12-01). With the compact pose (~435 bytes,
# unreliable) a lost packet is one pose missing (STALL=0.07/0.5); a hiccup, several in a row (STALL=0.3/1.0). The
# snapshot's own sample (the body's place) still comes. Measured 2026-12-01: 0.3/1.0 before the gap handling, frozen
# frames 14.6% and a 15.9-degree jump when poses came again; after, 4.5% and none over 5.8 (B acting); 0.07/0.5
# (A acting): 10/10, the worst while jacked a fast arm swing cut short between the poses around the lost one (25).
# A first-person actor with 0.3/1.0 goes over STALL_P95 (p95 36-83, bots 2026-12-01): in a gap the body goes toward the
# event's own clip, and a first-person body's pose isn't that clip's - at the same clip frame 30-60 degrees off at the
# hips and hands (its game turns them for the camera), the difference changing through the move. Carrying the clip's
# motion on from the gap's start drifted further (72); held still is worse (the arms turn ~150 degrees a second in the
# shelf push: 0.3 s held, p95 80). A third-person actor's pose is the clip's: under STALL_P95.
STALL_ON = """TJS_STALL = { len = %f, period = %f, t0 = os.clock() + 0.6, orig = {}, dropped = 0, on = true }
local S = TJS_STALL
for i, h in ipairs(coop8_snapshot_handlers or {}) do
  S.orig[i] = h
  coop8_snapshot_handlers[i] = function(lines, t, now)
    local e = os.clock() - S.t0
    if TJS_STALL == S and S.on and e >= 0 and (e %% S.period) < S.len then S.dropped = S.dropped + 1 return end
    return h(lines, t, now)
  end
end
return 'snapshots held back ' .. S.len .. ' s of every ' .. S.period .. ' s (' .. #S.orig .. ' handlers)'"""
STALL_OFF = ("local S = TJS_STALL if not S then return 'none' end S.on = false "
             "for i, h in pairs(S.orig) do coop8_snapshot_handlers[i] = h end TJS_STALL = nil "
             "return 'snapshots dropped: ' .. S.dropped")
STALL_P95 = 30.0
# The actor's snapshot (coop8_snap_text: the sample, the pose, the enemies...) must fit one unreliable packet of Steam's
# legacy P2P: CoopNet sends a bigger one reliably (4 bytes of its own + the text over 1200: CoopNet.cs SendLegacy), and
# one lost packet then holds back every later snapshot until it's resent - the stalls above (review 2026-12-01).
SNAP_MAX = 1196
SNAP_LEN = "return tostring(coop8_snap_text and #coop8_snap_text or -1)"


def main_live():
    import v8bots

    def lua(c, code, t=15):
        ok, r = v8bots.lua(c, code, t)
        return (str(r) if ok else "ERR " + str(r)).strip()

    actor = os.environ.get("ACTOR", "A")
    viewer = "B" if actor == "A" else "A"
    prop = os.environ.get("PROP", "sm83_219_Shelf_00_MoveBreak")
    action = os.environ.get("ACTION", "jack")
    shown = lua(viewer, "local g, s = coop8_ghost_body() return tostring(g ~= nil and s)")
    if shown != "true":
        print("SKIP %s doesn't draw %s's body (%s) - both bots in the game, linked" % (viewer, actor, shown))
        return 3
    if action == "fall":
        return main_fall(lua, actor, viewer)
    where = lua(actor, FIND_PROP % prop)
    if len(where.split()) != 3:
        print("SKIP no %s within 80 m of %s (%s)" % (prop, actor, where))
        return 3
    px, py, pz = [float(v) for v in where.split()]
    # the actor beside the prop (the interaction brings it to its own start spot), the viewer 5 m off, watching
    lua(actor, "return B.warp(%f, %f, %f)" % (px + 1.3, py, pz))
    lua(viewer, "return B.warp(%f, %f, %f)" % (px + 4.3, py, pz + 2.0))
    time.sleep(2.0)
    rec = open(os.path.join(HERE, "pose_rec.lua"), encoding="utf-8").read()
    jl = "{" + ",".join("'%s'" % j for j in JOINTS) + "}"
    lua(viewer, "POSE_REC_MODE = 'ghost' POSE_REC_JOINTS = %s POSE_REC_SECS = 40 return 1" % jl)
    print(viewer, lua(viewer, rec))
    lua(actor, "POSE_REC_MODE = 'self' POSE_REC_JOINTS = %s POSE_REC_SECS = 40 return 1" % jl)
    print(actor, lua(actor, rec))
    time.sleep(1.5)
    stall = os.environ.get("STALL")
    if stall:
        held, every = [float(x) for x in stall.split("/")]
        print(viewer, lua(viewer, STALL_ON % (held, every)))
    print(actor, "starts the interaction of", prop, "at %.1f %.1f %.1f:" % (px, py, pz),
          lua(actor, "return tostring(pcall(TJS_PROP.call, TJS_PROP, 'startInteract()'))"))
    t0, seen, ended, l0, snap_len = time.time(), None, None, [], []
    while time.time() - t0 < 25:
        s = lua(actor, JACKED, 5)
        if s == "true" and seen is None: seen = time.time() - t0
        if s == "true":
            l0.append(lua(viewer, GHOST_L0, 5))
            n = lua(actor, SNAP_LEN, 5)
            if n.lstrip("-").isdigit(): snap_len.append(int(n))
        if seen is not None and s == "false":
            ended = time.time() - t0
            break
        time.sleep(0.3)
    print("actor jacked from %s s to %s s; the body's layer 0 in %s meanwhile: %s" % (seen, ended, viewer, ", ".join(l0)))
    time.sleep(2.0)
    if stall: print(viewer, lua(viewer, STALL_OFF))
    data = fetch(lua, actor, viewer)
    A, Bs = parse(data["A"], len(JOINTS)), parse(data["B"], len(JOINTS))
    print("viewer %s: %d frames, actor %s: %d frames" % (viewer, len(A), actor, len(Bs)))
    if seen is None:
        print("FAIL the actor was never jacked (the interaction didn't start)")
        return 1
    if len(Bs) < 30:
        print("FAIL too few frames from the actor")
        return 1
    first_person = lua(actor, "local m = sdk.find_type_definition('app.UtilApp'):get_method('isTPSGameMode') return tostring(m:call(nil))") == "false"
    if first_person and not stall:
        print("the actor plays in first person: the move's own clip on the friend's body (its pose only until that is in)")
        rows = analyse_clip(A, Bs)
    else:
        rows, _ = analyse(A, Track(Bs), stall=bool(stall))
    # the event's own clip plays under the stream (what shows while the stream blends in and out)
    jk = [x.split() for x in l0]
    jk = [(float(x[2]), float(x[3])) for x in jk if len(x) == 4 and x[0] == str(JACK_BANK)]
    moving = any(b[1] != a[1] for a, b in zip(jk, jk[1:]))
    rows.append(("the friend's body plays the event's borrowed clip while jacked: bank %d, EndFrame > 0, frame moving "
                 "(%d samples)" % (JACK_BANK, len(jk)), bool(jk) and all(e > 0 for e, _ in jk) and moving))
    rows.append(("the actor's snapshots while jacked fit one unreliable Steam packet: at most %d bytes (%s)" % (
        SNAP_MAX, ", ".join(str(n) for n in snap_len) or "none read"), bool(snap_len) and max(snap_len) <= SNAP_MAX))
    if first_person and not stall:
        kinds = lua(actor, "return tostring(coop8_ghost_pose_send(true, false, true, false))")
        rows.append(("and carry the pose as \"posef\", for the friend's game until the clip is in (%s)" % kinds, kinds == "posef" and max(snap_len) > 100))
    return report(rows)


def fetch(lua, actor, viewer):
    """Stops both recorders and reads their rows (+ the viewer's events); saved to TJS_DUMP if set."""
    lua(viewer, "POSE_REC.done = true return 1")
    lua(actor, "POSE_REC.done = true return 1")
    data = {}
    for c, name in ((viewer, "A"), (actor, "B")):
        rows, i = [], 1
        while True:
            r = lua(c, "local t = {} for k = %d, math.min(%d, #POSE_REC.rows) do t[#t + 1] = POSE_REC.rows[k] end "
                       "return #POSE_REC.rows .. '#' .. table.concat(t, ';')" % (i, i + 299), 30)
            total, _, body = r.partition("#")
            if body: rows.extend(body.split(";"))
            i += 300
            if not total.isdigit() or i > int(total): break
        data[name] = rows
    # the friend's body events the viewer received (when they came), for reading a dump frame by frame
    data["E"] = [e for e in lua(viewer, "return table.concat(POSE_REC.ev or {}, ';')", 30).split(";") if "|" in e]
    d = os.environ.get("TJS_DUMP")
    if d:
        os.makedirs(d, exist_ok=True)
        for name in "ABE":
            with open(os.path.join(d, name + ".txt"), "w", encoding="utf-8") as fh:
                fh.write(chr(10).join(data[name]))
    return data


LAYER0 = ("local mo = B.player():call('getComponent(System.Type)', sdk.typeof('via.motion.Motion')) "
          "return tostring(mo:call('getLayer', 0):call('get_MotionID')) .. ' ' .. tostring(mo:call('get_TargetBankType'))")
# A layer-0 clip and the blend it came in with (TreeLayer InterpolationFrame / InterpolationCurve: 0 linear, 1 smooth /
# InterpolationMode: 1 FrontFade, the old pose held still, 2 CrossFade, the old clip playing on under the new) in the
# actor's own body (SELF_MO) or the friend's body in the viewer (GHOST_MO). The game blends into a drop over 20 frames
# and into a landing over 10, smooth, FrontFade (bot A, 2026-12-01); the friend's body took 4, linear, CrossFade for
# every body action: the legs flicked into the drop pose (R_Shin 13 degrees a frame, the actor's own under 4) - and with
# the game's length but CrossFade, the drop (a 40-frame loop) wrapped to its first pose under a landing: 12 in a frame.
L0_BLEND = ("local mo = %s if not mo then return 'none' end local l = mo:call('getLayer', 0) "
            "return string.format('%%s %%.1f %%s %%s', tostring(l:call('get_MotionID')), l:call('get_InterpolationFrame') or -1, "
            "tostring(l:call('get_InterpolationCurve')), tostring(l:call('get_InterpolationMode')))")
SELF_MO = "B.player():call('getComponent(System.Type)', sdk.typeof('via.motion.Motion'))"
GHOST_MO = ("(function() local g = coop8_ghost_body() return g and g:call('getComponent(System.Type)', "
            "sdk.typeof('via.motion.Motion')) end)()")


def blends_seen(samples):
    """{clip: (frames, curve, mode)} for the drop / landing clips (400-499) in L0_BLEND answers, as first seen."""
    out = {}
    for s in samples:
        f = s.split()
        if len(f) == 4 and f[0].isdigit() and 400 <= int(f[0]) < 500 and int(f[0]) not in out:
            try: out[int(f[0])] = (float(f[1]), f[2], f[3])
            except ValueError: pass
    return out


def main_fall(lua, actor, viewer):
    """The actor 3 m up where it stands, dropping; the viewer 4 m off on the ground, watching."""
    pos = lua(actor, "local p = B.player():call('get_Transform'):call('get_Position') "
                     "return string.format('%.3f %.3f %.3f', p.x, p.y, p.z)")
    px, py, pz = [float(v) for v in pos.split()]
    print(actor, "layer 0 / bank type before:", lua(actor, LAYER0))
    lua(viewer, "return B.warp(%f, %f, %f)" % (px + 3.0, py, pz + 2.6))
    time.sleep(2.0)
    rec = open(os.path.join(HERE, "pose_rec.lua"), encoding="utf-8").read()
    jl = "{" + ",".join("'%s'" % j for j in JOINTS) + "}"
    lua(viewer, "POSE_REC_MODE = 'ghost' POSE_REC_JOINTS = %s POSE_REC_SECS = 40 return 1" % jl)
    print(viewer, lua(viewer, rec))
    lua(actor, "POSE_REC_MODE = 'self' POSE_REC_JOINTS = %s POSE_REC_SECS = 40 return 1" % jl)
    print(actor, lua(actor, rec))
    time.sleep(1.5)
    print(actor, "put 3 m up:", lua(actor, "return B.warp(%f, %f, %f)" % (px, py + 3.0, pz)))
    t0, seen, ended = time.time(), None, None
    own_bl, body_bl = [], []
    while time.time() - t0 < 8:
        s = lua(actor, LAYER0, 5).split()
        cid = int(s[0]) if s and s[0].isdigit() else -1
        own_bl.append(lua(actor, L0_BLEND % SELF_MO, 5))
        body_bl.append(lua(viewer, L0_BLEND % GHOST_MO, 5))
        if 400 <= cid < 500 and seen is None: seen = time.time() - t0
        if seen is not None and not 400 <= cid < 500:
            ended = time.time() - t0
            break
    print("actor dropping / landing from %s s to %s s" % (seen, ended))
    t1 = time.time()
    while time.time() - t1 < 2.5:           # (the friend's body follows a moment later)
        body_bl.append(lua(viewer, L0_BLEND % GHOST_MO, 5))
    data = fetch(lua, actor, viewer)
    A, Bs = parse(data["A"], len(JOINTS)), parse(data["B"], len(JOINTS))
    print("viewer %s: %d frames, actor %s: %d frames; events: %s" % (viewer, len(A), actor, len(Bs),
          ", ".join(e.partition("|")[2][:24] for e in data["E"])))
    if len(Bs) < 30:
        print("FAIL too few frames from the actor")
        return 1
    rows, _ = analyse(A, Track(Bs), action="fall")
    own, body = blends_seen(own_bl), blends_seen(body_bl)
    both = sorted(set(own) & set(body))
    rows.append(("the friend's body blends into each drop / landing clip as the actor's own game did (frames/curve/mode): "
                 "%s" % (", ".join("%d %.0f/%s/%s vs %.0f/%s/%s" % ((c,) + body[c] + own[c]) for c in both) or
                         "none seen in both: %s / %s" % (own, body)),
        bool(both) and all(abs(body[c][0] - own[c][0]) <= 0.5 and body[c][1:] == own[c][1:] for c in both)))
    return report(rows, tag="TJS-fall")


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[1] == "--dump":
        sys.exit(main_dump(sys.argv[2]))
    sys.exit(main_live())
