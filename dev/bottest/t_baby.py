"""t_baby.py <case>... (dev only, after baby_chase.sh): House Beneviento's baby with two players
  far     A by the baby, B a long way off: B's game keeps it
  unseen  A hides unseen, and the baby passes A's cabinet: it stays B's
  near    A hides before its eyes: it comes for A
  hide    A hides unseen, B in the open: B's game runs it and it goes for B
  both    both hide: nobody takes it over, it stays in both games
  caught  A is caught: down, and B gets A up
  caught2 the same in the corridor
  out     A comes out again: it is A's"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import re
from baby_lib import *
near_it = lambda l: float(re.search(r" d(\d+\.\d)", l).group(1)) if " d" in l else 99.0
where = lambda l: (lambda m: m and (float(m[1]), float(m[2])))(re.search(r"(?:RUNS|copy) (-?[\d.]+),(-?[\d.]+)", l))
def meet(tries=6):
    """A walks into its way: 3.5 m before it, where it is heading (it goes its own round through the corridors, and passed a player who only stood in one of them)"""
    last = where(line("A"))
    for _ in range(tries):
        w = watch(4, until=lambda d: "DOWN" in d["A"], show=False); now = where(w[-1][1]["A"])
        if "DOWN" in w[-1][1]["A"]: return w
        if now and last and near_it(w[-1][1]["A"]) > 5:
            dx, dz = now[0] - last[0], now[1] - last[1]; n = (dx * dx + dz * dz) ** .5
            if n > .5: warp("A", now[0] + dx / n * 3.5, -22.8, now[1] + dz / n * 3.5); print("   A in its way", w[-1][1]["A"][:120], flush=True)
        last = now
    return None
# (Places it can walk to and from only: the corridor from the hall to the bedroom bends at HALL and BEND. Until 2026-12-30 several stood behind that
#  corridor's wall, x -300, z -1 to 5.5: put there it walked against the wall for good, 5.1 m from a player in the bedroom, and "within 5 m" let it pass.)
HALL, BEND, HERE = (-294.1, -2.2), (-297.3, 7.0), 3.5
for case in sys.argv[1:]:
    print("==", case, time.strftime("%H:%M:%S"), flush=True)
    if not has(line("A")) and not has(line("B")): ok("the baby is there at the start of " + case, False); continue
    if case == "far":
        free("A"); warp("B", -279.3, -24.3, 12.6); w = watch(36)
        ok("the baby stays in the far player's game", all(has(d["B"]) for t, d in w)); ok("and in the near player's", all(has(d["A"]) for t, d in w))
    if case == "hide":
        free("A"); free("B"); warp("B", -303.5, -22.8, -5.2); time.sleep(1); ok("A is hidden", locker_lab("A"))
        w = watch(25); ok("the baby is in both games", has(w[-1][1]["A"]) and has(w[-1][1]["B"])); ok("the friend's game runs it", runs(w[-1][1]["B"]) and not runs(w[-1][1]["A"]))
    if case == "both":
        warp("B", BEND[0], -22.8, BEND[1]); free("A"); ok("A is hidden", locker_lab("A")); put(-303.4, -23.0, 11.0); time.sleep(2)
        r0 = runner(); free("B"); ok("B is hidden", locker_bed("B")); w = watch(20)
        ok("somebody runs it", r0 is not None); ok("it stays with the one it hunted", all(runs(d[r0]) for t, d in w if r0)); ok("in both games", all(has(d["A"]) and has(d["B"]) for t, d in w))
    if case == "near":
        # (it comes by itself; whether it saw A get in is its own memory's word: LOST = it did not, then it is B's)
        free("A"); warp("B", -300.1, -22.8, -5.2); warp("A", -303.4, -22.9, 12.0)
        w = watch(45, until=lambda d: runs(d["A"]) and near_it(d["A"]) < HERE); ok("it comes for A by itself", near_it(w[-1][1]["A"]) < HERE)
        ok("A is hidden", locker_lab("A")); lost = "LOST" in line("A") or not runs(line("A")); w = watch(16)
        print("it", "did not see" if lost else "saw", "A get in")
        ok("it goes for B then" if lost else "A's game keeps it, and it comes for A", runs(w[-1][1]["B" if lost else "A"]))
    if case == "unseen":
        free("A"); free("B"); warp("B", -300.1, -22.8, -5.2); put(HALL[0], -23.0, HALL[1]); warp("A", -279.3, -24.3, 12.6); time.sleep(5)   # (the baby first: far from both for a moment it leaves, as in the plain game)
        ok("B's game runs it: B is nearest", runner() == "B"); ok("A is hidden", locker_lab("A")); free("B"); put(-303.4, -23.0, 10.5); w = watch(14)
        ok("it stays B's though A's cabinet is nearest", all(runs(d["B"]) and not runs(d["A"]) for t, d in w)); ok("A is left alone", hidden("A"))
    if case in ("caught", "caught2"):
        hall = case == "caught2"; do("A", "coop8_revive_raise('test') return 1"); free("A"); free("B"); x, z = (-296.2, 4.0) if hall else (-303.4, 12.0)
        warp("A", x, -22.8, z)                    # B behind the bedroom's bed till it has A (standing in the corridor B was caught instead)
        warp("B", -286.5, -24.3, 12.4); t0 = time.time()
        while time.time() - t0 < 25 and (runner() != "A" or near_it(line("B")) < 8):
            if near_it(line("B")) < 8: free("B"); warp("B", -286.5, -24.3, 12.4)        # (still in its bite from the case before: it had B for good, and never came for A)
            time.sleep(.5)
        if not hall: put(-303.4, -23.0, 9.5)      # (in the hall it comes by itself: put there in the middle of a move, it stands still for good)
        do("A", "return B.god_off()"); w = (meet() if hall else None) or watch(28, until=lambda d: "DOWN" in d["A"]); ok("the baby catches A: down, not dead", "DOWN" in w[-1][1]["A"])
        if "DOWN" not in w[-1][1]["A"]: do("A", "return B.god_on()"); continue
        warp("B", *((-300.1, -22.8, -5.2) if hall else (HALL[0], -22.8, HALL[1])))        # (B out of its reach for these 14 s: it never lets go of a player who cannot die)
        w = watch(14); ok("it goes over to B, the one standing", runs(w[-1][1]["B"]) and not runs(w[-1][1]["A"])); ok("and leaves A", not any("Swallow" in d["A"] and runs(d["A"]) for t, d in w if t > 6))
        free("B"); time.sleep(.3); put(*((-300.1, -23.0, 10.5) if hall else (BEND[0], -23.0, BEND[1])))       # (within 12 m of A: further off the game takes it away)
        x, y, z = [float(v) for v in do("A", "local p=B.player():call('get_Transform'):call('get_Position') return p.x..' '..p.y..' '..p.z").split()]
        warp("B", x + 0.8, y + 0.1, z); w = watch(9, until=lambda d: "DOWN" not in d["A"]); ok("B gets A up again", "DOWN" not in w[-1][1]["A"])
        do("A", "return B.god_on()")
    if case == "swap":                     # handed over again and again: it never stands there for good
        warp("A", -300.1, -22.8, 11.0); warp("B", -300.1, -22.8, -5.2); time.sleep(1); still = 0
        for n in range(6):
            c = "AB"[n % 2]; warp("A", -300.1, -22.8, 11.0); warp("B", -300.1, -22.8, -5.2)      # (its catches drag them off, and it leaves when everybody is far)
            put(*((BEND[0], -23.0, BEND[1]) if c == "A" else (HALL[0], -23.0, HALL[1]))); w = watch(13, show=False)
            at = [re.search(r"(?:RUNS|copy) (-?[\d.]+),(-?[\d.]+)", d[c]) for t, d in w if t > 8]; at = {m.groups() for m in at if m}
            print(n, c, "runner", [k for k in "AB" if runs(w[-1][1][k])], len(at), "places", w[-1][1][c], flush=True); still += len(at) < 2 and "Swallow" not in w[-1][1][c]; free("A"); free("B")
        ok("it goes on after every hand-over", still == 0)
    if case == "out":
        put(-303.4, -23.0, 10.0); warp("A", -303.4, -22.9, 13.0); w = watch(12, until=lambda d: runs(d["A"]) and not runs(d["B"]))
        ok("A's game runs it once A is out", runs(w[-1][1]["A"]))
print("T-BABY", "PASS" if not bad else "FAIL " + "; ".join(bad))
