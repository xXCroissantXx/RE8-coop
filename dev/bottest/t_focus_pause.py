"""t_focus_pause.py (dev; both games in play and linked): does a game stand still when its window loses the focus (tab out) in co-op? Waits for the owner to
be idle 60 s, puts A's window in front, then B's, and reads A's pause bits and whether its world moves. 2026-12-28, after t_mech_down stood still once."""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
import start_pair as sp
from hwlib import lua
READ = """if not FPX2 then FPX2 = { n = 0, h = 0, bits = 0, e = 0 }
 for _, nm in ipairs({ 'updatePauseState', 'updatePauseForModule' }) do local m = sdk.find_type_definition('app.PauseManager'):get_method(nm)
  if m then sdk.hook(m, function(args) FPX2.h = FPX2.h + 1 FPX2.bits = sdk.to_int64(args[3]) & 0xFFFFFFFF end, function(r) return r end) end end
 re.on_application_entry('UpdateBehavior', function() FPX2.n = FPX2.n + 1 end) end
local k, n = 0, 0 for _, x in pairs(coop8_enemies.tracked) do local ok, m = pcall(function() return x.go:call('getComponent(System.Type)', sdk.typeof('via.motion.Motion')):call('getLayer', 0):call('get_Frame') end) if ok and m then k = k + m n = n + 1 end end
local p = B.player():call('getComponent(System.Type)', sdk.typeof('via.motion.Motion')):call('getLayer', 0):call('get_Frame')
return string.format('bits %x hooks %d frames %d | %d enemies motion %.1f own %.1f role %s', FPX2.bits, FPX2.h, FPX2.n, n, k, p or -1, tostring(coop8_join_role()))"""
def look(tag):
    for c in "AB": a = lua(c, READ); time.sleep(1); print("%-28s %s: %s -> %s" % (tag, c, a, lua(c, READ)), flush=True)
end = time.time() + 60
while sp.idle_seconds() < 60 and time.time() < end: time.sleep(2)
if sp.idle_seconds() < 60: print("the owner is at the PC: not tried"); look("untouched"); sys.exit(2)
pid = sp.copy_pids(); w = {c: sp.window_of(pid[c]) for c in "AB"}
look("as it is")
for c, o in (("A", "B"), ("B", "A")):
    sp.bring_to_front(w[c]); time.sleep(2); look(c + " in front"); sp.bring_to_front(w[o]); time.sleep(2); look(c + " lost the focus"); time.sleep(3); look("7 s later")
