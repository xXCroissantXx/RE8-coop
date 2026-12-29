"""ff_last.py <flow> <seconds> (dev): the host's story of a flow pushed step by step (scenes skipped) till it has no next step or the time is up; steps of both printed"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
import ch_start as cs
from hwlib import lua
flow, end = sys.argv[1], time.time() + float(sys.argv[2]); host = "A" if lua("A", "return tostring(coop8_join_role())") == "host" else "B"
def at(c): return dict(w.split("=") for w in (cs.state(c).get("flows") or "").split() if "=" in w).get(flow)
seen, same = [], 0
while time.time() < end and same < 8:
    v = at(host); print(end="") if seen and seen[-1] == v else print(f"{at('A')}/{at('B')}", end=" ", flush=True)
    same = same + 1 if seen and seen[-1] == v else 0; seen.append(v)
    for c in "AB": lua(c, "local e = coop8_event_running(os.clock()) if e then coop8_skip_scene('bot') end return 1")
    lua(host, f'sdk.get_managed_singleton("app.LevelFlowManager"):call("sendNextNode","{flow}") return 1'); time.sleep(2.5)
print("\nat", at("A"), at("B"), cs.state("A").get("chapter"), cs.state("B").get("chapter"))
