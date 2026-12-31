"""t_blast.py (dev only, two games linked, side by side): a bomb of A's seen and heard going off in B's game, once, in the right place; B's own unchanged"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from story_run import src, lua
bad = []
def ok(w, v, more=""): print("PASS" if v else "FAIL", w, more, flush=True); v or bad.append(w)
def do(c, t): o, r = lua(c, t); return r.strip().split("\n")[-1]
ST = "local n=0 for _ in pairs(coop8_blast.air) do n=n+1 end local d=0 for k,l in pairs(coop8_blast.pool) do for _,o in ipairs(l) do if o.go:call('get_DrawSelf') then d=d+1 end end end return coop8_blast.said..' '..coop8_blast.shown..' '..coop8_blast.boomed..' '..n..' '..d..' '..#coop8_blast.lit"
def st(c): return [int(x) for x in do(c, ST).split()]
hp = lambda c: do(c, "local d=B.damage_controller() return d and string.format(\"%.0f\", d:call(\"get_health\")) or \"?\"")
for kind, up in (("ThrowableDynamitetStock", .4), ("FlashBangStock", .4), ("GrenadeBombStock", .4), ("BombStock", .05)):
    a0, b0, h0 = st("A"), st("B"), hp("B")
    do("A", f"BOOM_K='{kind}' BOOM_FUSE=2.0 BOOM_UP={up} return 1"); at = do("A", src("snip/_bomb_mine.lua")); time.sleep(1.0)
    b1 = st("B"); ok(kind + ": B sees it lying there", b1[3] == 1 and b1[4] == 1, b1)
    pos = do("B", "for _,a in pairs(coop8_blast.air) do local p=a.o and a.o.tr:call('get_Position') return p and string.format('%.2f %.2f %.2f',p.x,p.y,p.z) or 'no model' end return 'none'")
    try: d = sum((float(x) - float(y)) ** 2 for x, y in zip(pos.split(), at.split())) ** .5
    except ValueError: d = 99
    ok(kind + ": within a metre of where it was put", d < 1.2, f"{pos} / {at}")
    if kind == "BombStock":                    # (a mine waits for an enemy: set off by hand, as the game does)
        do("A", "local l=sdk.get_managed_singleton('app.ShellManager'):get_field('BombStock'):get_field('UsedList') l:call('get_Item',0):call('explode') return 1")
    time.sleep(2.2); b2 = st("B"); a2 = st("A")
    ok(kind + ": it went off in B's game, once", b2[2] == b0[2] + 1, b2); ok(kind + ": and is no longer shown lying there", b2[3] == 0 and b2[4] == 0, b2)
    ok(kind + ": A shows none twice", a2[1:3] == a0[1:3], a2); time.sleep(3.2); ok(kind + ": B's spare one is back", st("B")[5] == 0); ok(kind + ": B not hurt by the show", h0 not in ("", "?", "nil") and hp("B") == h0, f"{h0} {hp('B')}")
# our own next bombs of the kind just shown for the friend: all of them to be seen (2026-12-29 review: the lent one, its mesh off, was the next to be thrown)
FREE = "return sdk.get_managed_singleton('app.ShellManager'):get_field('ThrowableDynamitetStock'):get_field('FreeList'):call('get_Count')"
SEEN = """local l=sdk.get_managed_singleton('app.ShellManager'):get_field('ThrowableDynamitetStock'):get_field('UsedList') local n,s=l:call('get_Count'),0
for i=0,n-1 do local m=l:call('get_Item',i):call('get_GameObject'):call('getComponent(System.Type)',sdk.typeof('via.render.Mesh')) if m and m:call('get_Enabled') then s=s+1 end end return n..' '..s"""
free = int(do("B", FREE)); print("spares in B:", free)
do("A", "local p=B.player():call('get_Transform'):call('get_Position') coop8_send_event(string.format('wblast dynamite %.2f %.2f %.2f',p.x,p.y+.5,p.z)) return 1"); time.sleep(.8)
ok("one is lent", st("B")[5] == 1, st("B"))
for i in range(min(free, 12)): do("B", "BOOM_K='ThrowableDynamitetStock' BOOM_FUSE=6.0 BOOM_UP=.4 return 1"); do("B", src("snip/_bomb_mine.lua"))
time.sleep(.3); n, s = do("B", SEEN).split(); ok("B's own bombs right after it can all be seen", int(n) >= min(free, 12) and n == s, f"{s} of {n}")
time.sleep(8)
print("T-BLAST", "PASS" if not bad else "FAIL " + "; ".join(bad))
