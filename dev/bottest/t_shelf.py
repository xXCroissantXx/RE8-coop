"""t_shelf.py (dev only, Chapter2_1, two games linked): the barn's barricade shelf (sm83_219_Shelf_00_MoveBreak@-25.9): A pushes it, B pulls it back, A pushes again.
Each time: the other player isn't taken along, the shelf and its next prompt are the same in both"""
import math, os, re, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from story_run import src, lua
bad = []
def ok(w, v, more=""): print("PASS" if v else "FAIL", w, more, flush=True); v or bad.append(w)
do = lambda c, t: lua(c, t)[1].strip()
ID = os.environ.get("SHELF", "sm83_219_Shelf_00_MoveBreak@-25.9"); AT = os.environ.get("AT", "-25.0,-44.0,171.5"); FAR = os.environ.get("FAR", "-22.0,-44.0,175.0")
def st(c):
    t = do(c, f"SH='{ID}' SH_N=nil " + src("snip/_shelf.lua")); g = lambda k: (re.search(k, t) or [None, "?"])[1]
    return dict(logic=g(r"BehaviorTree 0: (\S+)"), move=g(r"MotionFsm2 0: (\S+)"), ok=g(r" ok=(\w+)"), push=g(r"InteractHold upd=(\w+)"), pull=g(r"InteractHold_Reverse upd=(\w+)"))
WHERE = "local p=B.player():call('get_Transform'):call('get_Position') local j=B.player():call('getComponent(System.Type)',sdk.typeof('via.motion.MotionJackFsm2')) return string.format('%.2f %.2f %.2f %s',p.x,p.y,p.z,tostring(coop8_ghost_our_jack and coop8_ghost_our_jack() or ''))"
JACK = "local m=B.player():call('getComponent(System.Type)',sdk.typeof('via.motion.Motion')) return tostring(m:call('getLayer',0):call('get_Jacked'))"
def where(c): return [float(v) for v in do(c, WHERE).split()[:3]]
P0 = [float(v) for v in AT.split(",")]
def press(c, what):          # (the player bot's real hold on its virtual pad)
    return do(c, f"PB.fight=false for _,t in ipairs(PB.things(6,true)) do if t.name:find('^{what}<sm83_219') then PB.did=nil PB.on=true PB.use(t) return 'goes for '..t.name end end return 'none here'")
def turn(who, what, name):
    o = "AB"[who == "A"]; do(who, f"return B.warp({AT})"); do(o, f"return B.warp({FAR})"); time.sleep(2.5); w0 = where(o); far = low = 0; held = 0
    m0 = st(who)["move"]; print("--", name, press(who, what), flush=True); t0 = time.time(); done = None; tries = 1
    while time.time() - t0 < 27 and not (done and time.time() - done > 5):
        if not done and st(who)["ok"] != ("true" if what == "InteractHold" else "false") : pass
        elif not done and st(who)["move"] != m0: done = time.time()
        if not done and time.time() - t0 > 7 * tries:          # (the bot missed the prompt: once more from the start)
            tries += 1; do(who, f"PB.on=false return B.warp({AT})"); time.sleep(1.5); print("   once more:", press(who, what), flush=True)
        w = where(o); held += do(o, JACK) == "true"; far = max(far, math.hypot(w[0] - w0[0], w[2] - w0[2])); low = max(low, abs(w[1] - w0[1])); time.sleep(.25)
    do(who, "PB.on=false return 1"); a, b = st("A"), st("B"); ok(f"{name}: it moved", done is not None); print("   A", a, "\n   B", b)
    ok(f"{name}: {o} isn't taken along", far < 0.6 and held == 0, f"moved {far:.2f} m (and {low:.2f} m up or down: a warp settles late in a fresh game), held in an event at {held} looks; from {w0} to {where(o)}")
    ok(f"{name}: the shelf looks the same", a["move"] == b["move"]); ok(f"{name}: the next prompt is the same", all(a[k] == b[k] for k in ("logic", "ok", "push", "pull")))
def restart(c):
    """the chapter from its start, as a Restart (nothing pushed there): the bots have no checkpoint of their own, so the jump is only called one"""
    import ch_start as cs
    do(c, "SHELF_JUMP = SHELF_JUMP or coop8_enemies_on_jump coop8_enemies_on_jump = function() return SHELF_JUMP('retry') end return 1")
    print("   restart", c, cs.start(c, "Chapter2_1"), flush=True); do(c, "coop8_enemies_on_jump = SHELF_JUMP return 1"); cs.past_scenes(c, 60)
    pb.load(c); do(c, "PB.on=false BOT_WALK = BOT_WALK or {} BOT_WALK.on, BOT_WALK.follow2, BOT_FOLLOW = false, false, false B.god_on() return 1")
def after_restart():
    do("A", f"return B.warp({AT})"); do("B", f"return B.warp({FAR})"); time.sleep(16); a, b = st("A"), st("B"); print("   A", a, "\n   B", b, flush=True); return a, b
import pb
calm = 0
for i in range(60):          # (the chapter's opening scenes first: in one, nothing is put on a prop)
    ev = [do(c, "return tostring(coop8_event_running(os.clock()))..' '..tostring(coop8_in_play())") for c in "AB"]
    calm = calm + 1 if ev == ["false true"] * 2 else 0
    if calm >= 4: break
    time.sleep(1)
print("   free of scenes after", i, "s:", ev, flush=True)
if "restart" in sys.argv:
    for c in "AB": pb.load(c); do(c, "PB.on=false B.god_on() return 1")
    turn("A", "InteractHold", "A pushes")
    restart("B"); a, b = after_restart(); ok("B alone restarts: A's stays pushed, and so B's is again", a["ok"] == b["ok"] == "true" and a["move"] == b["move"])
    restart("A"); restart("B"); a, b = after_restart(); ok("both restart: it's beside the door in both, as at the checkpoint", a["ok"] == b["ok"] == "false" and a["push"] == b["push"] == "true")
    turn("B", "InteractHold", "B pushes in the new world")
    print("T-SHELF", "PASS" if not bad else "FAIL " + "; ".join(bad)); sys.exit()
if "scene" in sys.argv:          # a push right after a scene that takes the players out of play: it stays pushed, in both
    for c in "AB": pb.load(c); do(c, "PB.on=false B.god_on() return 1")
    do("A", f"return B.warp({AT})"); do("B", f"return B.warp({FAR})"); time.sleep(12)
    for c in "AB": do(c, "T_PLAY = T_PLAY or coop8_in_play T_UNTIL = os.clock() + 3 coop8_in_play = function() if os.clock() < T_UNTIL then return false end coop8_in_play = T_PLAY return T_PLAY() end return 1")
    time.sleep(3.2); print("--", press("A", "InteractHold"), flush=True); time.sleep(16); do("A", "PB.on=false return 1"); a, b = st("A"), st("B"); print("   A", a, "\n   B", b)
    ok("pushed right after a scene: it stays pushed", a["ok"] == "true"); ok("and in the friend's game", b["ok"] == "true" and a["move"] == b["move"])
    print("T-SHELF", "PASS" if not bad else "FAIL " + "; ".join(bad)); sys.exit()
if "break" in sys.argv:          # broken in A (as by a lycan's blow) after a push: broken in B too
    for c in "AB": pb.load(c); do(c, "PB.on=false B.god_on() return 1")
    turn("A", "InteractHold", "A pushes"); BR = lambda c, look: do(c, f"SH='{ID}' SH_LOOK={look} " + src("snip/_shelfbreak.lua"))
    print("   before", BR("A", "true"), "//", BR("B", "true"), flush=True); print("   A breaks it:", BR("A", "nil"), flush=True); time.sleep(8); a, b = BR("A", "true"), BR("B", "true"); print("   A", a, "\n   B", b)
    ok("broken in both", "broken=true" in a and "broken=true" in b); ok("in the same state", re.search(r"node=\S+", a)[0] == re.search(r"node=\S+", b)[0])
    print("T-SHELF", "PASS" if not bad else "FAIL " + "; ".join(bad)); sys.exit()
for c in "AB": pb.load(c); do(c, "PB.on=false B.god_on() return 1")
if "words" not in sys.argv: turn("A", "InteractHold", "A pushes"); turn("B", "InteractHold_Reverse", "B pulls it back"); turn("A", "InteractHold", "A pushes again"); turn("A", "InteractHold_Reverse", "A pulls it back")
# the whole state told again (as after a link was down), then an old word of an earlier push (a friend whose room was unloaded): the pull back stays
SAY = "local o={} for _,f in ipairs(coop8_resync_providers) do local k,r=pcall(f) for _,l in ipairs(k and type(r)=='table' and r or {}) do if tostring(l):find('sm83_219',1,true) and not tostring(l):find('^fsm') then o[#o+1]=l end end end return table.concat(o,';')"
HEAR = "for l in string.gmatch([[%s]],'[^;]+') do for _,h in ipairs(coop8_event_handlers) do pcall(h,l,nil) end end return 1"
ws = {c: do(c, SAY) for c in "AB"}; print("   told again:", ws); ok("both tell the same move, no bare push", sorted(ws["A"].split(";")) == sorted(ws["B"].split(";")) and "gshelf" in ws["A"] and "gsuccess" not in ws["A"])
do("B", HEAR % ws["A"]); do("A", HEAR % ws["B"]); sid = (re.search(r"gshelf (" + re.escape(ID) + r"\S*)", ws["A"]) or [0, "none"])[1]; print("   the shelf:", sid); do("B", HEAR % f"gshelf {sid} 1 1;gsuccess {sid}"); time.sleep(7)
a, b = st("A"), st("B"); ok("told again, an old push too: still pulled back in both", a["ok"] == b["ok"] == "false" and a["push"] == b["push"] == "true", f"{a} {b}")
# a push told with no picture of it (their shelf's animation came while the link was down): the shelf itself must move too
m0 = st("B")["move"]; do("B", HEAR % f"gshelf {sid} 1 50"); time.sleep(12); b = st("B"); ok("a push heard of only by word: it stands before the door", b["ok"] == "true" and b["move"] != m0, f"was {m0}: {b}")
print("T-SHELF", "PASS" if not bad else "FAIL " + "; ".join(bad))
