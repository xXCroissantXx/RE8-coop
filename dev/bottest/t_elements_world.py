"""t_elements_world.py (dev test, one bot in play): a whole world written with the normal list reader and with coop8_elements' fallback
for every list must be the same text (REFramework gives a list without get_elements about 1 time in 1000).
    python -I t_elements_world.py A"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hwlib import *  # noqa: F401,F403

r = on_update(sys.argv[1] if len(sys.argv) > 1 else "B", """local secs = coop8_hostworld_snapshot()
local function text() local l = coop8_hostworld_write(secs) return type(l) == "table" and table.concat(l, "\\n") or tostring(l) end
local a, again = text(), text()
local keep, used = coop8_elements, 0
coop8_elements = function(arr)
    if arr == nil then return nil end
    used = used + 1
    return keep({ call = function(_, ...) return arr:call(...) end })
end
local ok, b = pcall(text)
coop8_elements = keep
if not ok then return "error " .. tostring(b) end
return string.format("%d characters, %d lists, normal twice: %s, fallback: %s", #a, used, a == again and "same" or "different", a == b and "same" or "different")""", 60)
check("a world's text with the fallback for every list", "normal twice: same, fallback: same" in r and ", 0 lists" not in r, r)
sys.exit(done("TEW"))
