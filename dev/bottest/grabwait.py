"""grabwait.py (dev): wait until an enemy grabs bot A's player (lycans out, provoked), see grab_rec.lua."""
import os, time
import lycans
ST = "return GRAB and string.format('%d %s %.2f %s', GRAB.n, GRAB.id, os.clock() - GRAB.t0, tostring(GRAB.intr)) or ('- ' .. tostring(GRAB_ERR))"
LAST = "local g = GRAB_LOG[#GRAB_LOG] return g and string.format('%d %s %s %.2f intr=%s holder=%s', g.n, g.id, g.name, g.dur, tostring(g.intr), tostring(g.holder)) or '-'"
PROVOKE = """local me = B.player():call('get_Transform'):call('get_Position')
local n = 0
for id, e in pairs(coop8_enemies.tracked) do
  local ok, p = pcall(function() return e.go:call('get_Transform'):call('get_Position') end)
  if ok and p and p.y > -90 and not e.dead and not coop8_enemies.puppets[id] then
    if math.sqrt((p.x-me.x)^2+(p.y-me.y)^2+(p.z-me.z)^2) < 30 and pcall(B.hurt, id, 1) then n = n + 1 end
  end
end
return 'provoked ' .. n"""


def wait(lua, limit=150):
    t0, tp = time.time(), 0
    while time.time() - t0 < limit:
        if time.time() - tp > 8:
            tp = time.time()
            p = lua("A", PROVOKE)
        s = lua("A", ST)
        if not s.startswith("-"):
            return s.split()
        time.sleep(0.15)
    print("no grab in %d s (%s, %s)" % (limit, p, s))
    return None
