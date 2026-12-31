"""t_mannequin.py (dev only; both games at ch10_pair.py Chapter10_2_3): Rose's mannequins (em1400) stand still while ANY player looks at them.
  nobody looks: it comes; only the one whose game doesn't run it looks: it stands (with the fix off, as in v0.8.4: it comes on under their eyes); both look away: it comes again"""
import os, sys, time, subprocess, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from story_run import src, lua
import pb
HERE = os.path.dirname(os.path.abspath(__file__)); bad = []
def ok(w, v, more=""): print("PASS" if v else "FAIL", w, more, flush=True); v or bad.append(w)
def do(c, t): o, r = lua(c, t); return r.strip().split("\n")[-1] if r.strip() else ""
FIND = "local b,bi for id,e in pairs(coop8_enemies.tracked) do if id:find('/em140%d') and not e.dead and coop8_alive(e.go) then b,bi=e,id break end end "
def man(c):
    r = do(c, FIND + """if not b then return '' end local q=b.go:call('get_Transform'):call('get_Position') local p=B.player():call('get_Transform'):call('get_Position')
      local th=b.up:call('get_think') coop8_hide.asking=true local ok,s=pcall(th.call,th,'isCameraInSight') coop8_hide.asking=false local au=b.up:call('get_actionUpdater') local ca=au and au:get_field('CurrentAction')
      return string.format('%s|%.2f|%.2f|%.2f|%s|%s|%.1f|%s', bi, q.x,q.y,q.z, coop8_enemies.puppets[bi] and 'copy' or 'runs', tostring(s), math.sqrt((p.x-q.x)^2+(p.z-q.z)^2), ca and ca:get_type_definition():get_name() or '-')""").split("|")
    return dict(id=r[0], p=tuple(map(float, r[1:4])), runs=r[4] == "runs", sees=r[5] == "true", d=float(r[6]), act=r[7]) if len(r) == 8 else None
def gaze(c, how):          # "at" it, "away" from it, None
    if how is None: return do(c, "PB.gaze=nil return 1")
    do(c, "PB.on=true PB.mode=nil PB.fight=false PB.gaze=function() " + FIND + f"if b then return b.go:call('get_Transform'):call('get_Position'), {'true' if how == 'away' else 'false'} end end return 1")
def moved(c, sec):
    a = man(c); time.sleep(sec); b = man(c); return (math.dist(a["p"], b["p"]), a, b) if a and b else (None, a, b)
for c in "AB": print(c, pb.load(c)[:80]); do(c, "B.god_on() PB.pause=false return 1")
