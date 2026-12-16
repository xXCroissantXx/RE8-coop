"""t_bag_stress.py <copy> [times] (dev test, one bot in play, nothing saved): the mod's own bag queue, hundreds of key items put in and taken
out as a friend's would be. Before v0.5.11 the queue ran around UpdateBehavior and the game crashed within about a hundred (2026-12-15:
c0000005 releasing an object, in whatever came next: the camera, the tutorial lists, the garbage collection). It belongs in
app.InventoryManager.doUpdate. The kit's way (a weapon put back) is run through the same place."""
import os, re, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hwlib import *
C, N = sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 600
lua(C, """coop8_items_test_gap = 0
TBS = { n = 0, outside = 0 }
for k = 1, %d do
    local q = coop8_items.inv_queue
    q[#q + 1] = { kind = "now", item = 2501715407, count = 1, why = "t_bag_stress" }
    q[#q + 1] = { kind = "remove", item = 2501715407, why = "t_bag_stress" }
end return 1""" % (N // 2))
end, left = time.time() + 120, "?"
while time.time() < end:
    time.sleep(2)
    if C not in sp.copy_pids():
        left = "the game is gone"; break
    left = lua(C, "return tostring(#coop8_items.inv_queue)", 15)
    if left == "0" or "timeout" in left:
        break
time.sleep(5)
alive = C in sp.copy_pids() and lua(C, "coop8_items_test_gap = nil return 'up'", 15) == "up"
check(f"{N} bag changes through the mod's queue", left == "0", left + " left")
check("the game still runs", alive)
done("TBS")
