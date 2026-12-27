"""at10.py (dev only): python -I at10.py AB : the view, chapter, player and flows of each game"""
import sys; sys.path.insert(0, __import__("os").path.dirname(__import__("os").path.abspath(__file__)))
import v8bots, ch10_start as c
for x in sys.argv[1]:
    print(x, v8bots.lua(x, c.WHERE)[1], "|", v8bots.lua(x, "local o={} for k,v in pairs(coop8_story_flows() or {}) do o[#o+1]=tostring(k)..'='..tostring(v) end return table.concat(o,' ')")[1][:200])
