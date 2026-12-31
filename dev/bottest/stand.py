"""stand.py (dev only): where both players are, several times a second, in the background: a place where one of them moves by itself
    python -I stand.py on | off         (off: prints every move over 0.3 m between two looks, with what the player was doing)"""
import sys
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua  # noqa: E402
ON = """STAND = { rows = {}, t = 0 }
if not STAND_HOOK then STAND_HOOK = true re.on_frame(function() local S = STAND if not S or os.clock() - S.t < .2 then return end S.t = os.clock() pcall(function()
 local p = B.player() local q = p:call('get_Transform'):call('get_Position') local jack = '-'
 pcall(function() local j = p:call('getComponent(System.Type)', sdk.typeof('app.PlayerUpdaterBase')) if j then jack = tostring(j:get_type_definition():get_name()) end end)
 S.rows[#S.rows + 1] = { os.date('%H:%M:%S'), q.x, q.y, q.z } end) end) end return 'on'"""
OFF = """local o, S = {}, STAND STAND = nil local a
for i, r in ipairs(S and S.rows or {}) do if a and math.abs(r[2]-a[2]) + math.abs(r[3]-a[3]) + math.abs(r[4]-a[4]) > .3 then o[#o+1] = string.format('%s  %.2f,%.2f,%.2f -> %.2f,%.2f,%.2f', r[1], a[2],a[3],a[4], r[2],r[3],r[4]) end a = r end
return #(S and S.rows or {}) .. ' looks\\n' .. table.concat(o, '\\n')"""
for c in "AB":
    print(c, lua(c, ON if sys.argv[1] == "on" else OFF)[:3000])
