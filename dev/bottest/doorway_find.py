"""doorway_find.py <Chapter> (dev only; one game, B, freshly in that chapter): loads the chapter's story folders 12 at a time and prints the doorways that turn up.
The game's story is a mess after it: fresh.sh next."""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
import ch_start as cs
from hwlib import lua, snip
assert cs.start("B", sys.argv[1]); cs.past_scenes("B", 40); lua("B", "DWF_LIST = nil return B.god_on()")
S = snip("_doorway_find.lua"); seen = set(); i = 1; n = 999
while i <= n:
    r = lua("B", f"DWF_FROM, DWF_N = {i}, 12 " + S, 30).split("\n"); n = int(r[0].split()[-1]); time.sleep(1.5)
    r = lua("B", "DWF_FROM, DWF_N = 1, 0 " + S, 30).split("\n")
    for l in r[1:]:
        if l not in seen: seen.add(l); print(sys.argv[1], i, l[:420], flush=True)
    i += 12
print(sys.argv[1], n, "folders,", len(seen), "doorways", flush=True)
