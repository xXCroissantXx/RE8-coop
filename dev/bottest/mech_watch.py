"""mech_watch.py (dev only): Heisenberg in both games, every second: python -I mech_watch.py [seconds] [lua for A first]"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip  # noqa: E402
ST = '''local I="c02_7_EnemySet_boss/em1310_SpawnInfo" local e=coop8_enemies.tracked[I] if not e then return "not out" end local l=e.go:call("getComponent(System.Type)",sdk.typeof("via.motion.Motion")):call("getLayer",0) local b=e.go:call("get_Transform"):call("get_Position")
local t=e.go:call("getComponent(System.Type)",sdk.typeof("app.CharacterConfigure")) local th=t and t:call("getReferenceContainer") th=th and th:call("get_think") local n="" if th then n=th:get_type_definition():get_name() for _,g in ipairs({"get_isThinkOff","get_currentActionName","get_currentStateName"}) do local ok,v=pcall(th.call,th,g) if ok and v~=nil then n=n.." "..g:sub(5).."="..tostring(v) end end end
local bt=e.go:call("getComponent(System.Type)",sdk.typeof("via.behaviortree.BehaviorTree")) for i=0,1 do local ok,v=pcall(function() return bt:call("getCurrentNodeName",i) end) if ok and v then n=n.." node"..i.."="..tostring(v) end end
return string.format("hp %.0f%s clip %d @%.1f,%.1f %s",e.dc:call("get_health"),coop8_enemies.puppets[I] and " copy" or "",l:call("get_MotionID"),b.x,b.z,n)'''
if __name__ == "__main__":
    for i in range(int(sys.argv[1]) if len(sys.argv) > 1 else 10):
        print("%2d A %s\n   B %s" % (i, lua("A", ST), lua("B", ST)), flush=True); time.sleep(1)
