"""gen_looks.py: the COOP8_LOOKS Lua table for coop8_ghost.lua, from the RE8 file-name list (data only). Each entry's
parts are the meshes in its folder that charsets.py / charsets2.py tried on bot B 2026-11-30 (same filters).

    python -I gen_looks.py <list file>      (prints the Lua table)
"""
import re
import sys

C, G = "character/ch/", "_ge/character/ch/"
# key, name, group, folder, keep (regex on the file name) or None
LOOKS = [
    ("ethan", "Ethan", "Heroes", None, None),
    ("chris", "Chris", "Heroes", G + "ch01/1300/", None),
    ("chris_nv", "Chris (night vision)", "Heroes", G + "ch01/2100/", None),
    ("chris_coat", "Chris (coat)", "Heroes", C + "ch09/3000/", None),
    ("chris_gear", "Chris (gear)", "Heroes", C + "ch09/3200/", None),
    ("rose", "Rose", "Heroes", G + "ch01/6000/", r"_(6000_body|6001_jacket|6004_slingbelt|6020_rose_face|6030_rose_eyes|6040_hair|6050_hand_r|6060_hand_l)$"),
    ("mia", "Mia", "Heroes", C + "ch09/0500/", None),
    ("dimitrescu", "Lady Dimitrescu", "Villains", C + "ch02/1000/", None),
    ("bela", "Bela", "Villains", C + "ch02/0000/", None),
    ("cassandra", "Cassandra", "Villains", C + "ch02/0100/", None),
    ("daniela", "Daniela", "Villains", C + "ch02/0200/", r"_(0200_body|0201_gpucloth|0220_face|0240_daniela_hair)$"),
    ("donna", "Donna", "Villains", C + "ch05/1000/", None),
    ("moreau", "Moreau", "Villains", C + "ch04/0000/", None),
    ("heisenberg", "Heisenberg", "Villains", C + "ch03/5000/", None),
    ("miranda", "Mother Miranda", "Villains", C + "ch09/4000/", None),
    ("elena", "Elena", "Villagers", C + "ch10/0600/", None),
    ("luiza", "Luiza", "Villagers", C + "ch10/0700/", None),
    ("leonardo", "Leonardo", "Villagers", C + "ch10/0800/", None),
    ("grigori", "Grigori", "Villagers", C + "ch10/0100/", None),
    ("anton", "Anton", "Villagers", C + "ch10/0200/", None),
    ("sebastian", "Sebastian", "Villagers", C + "ch10/0300/", None),
    ("roxana", "Roxana", "Villagers", C + "ch10/0500/", None),
    ("houndwolf1", "Hound Wolf 1", "Soldiers", C + "ch09/3500/", None),
    ("houndwolf2", "Hound Wolf 2", "Soldiers", C + "ch09/3600/", None),
    ("houndwolf3", "Hound Wolf 3", "Soldiers", C + "ch09/3700/", None),
    ("houndwolf4", "Hound Wolf 4", "Soldiers", C + "ch09/3800/", None),
    ("houndwolf5", "Hound Wolf 5", "Soldiers", C + "ch09/3900/", None),
    ("soldier_mask", "Soldier (masked)", "Soldiers", C + "ch09/5000/", None),
    ("soldier_helmet", "Soldier (helmet)", "Soldiers", C + "ch09/5100/", None),
    ("canino", "Canino", "Soldiers", G + "ch20/1000/", None),
    ("agent", "Agent", "Soldiers", C + "ch09/6500/", None),
    ("lycan", "Lycan", "Monsters", C + "ch13/0100/", r"_0100_(body00|face00|hair00)$"),
    ("lycan_hood", "Lycan (hooded)", "Monsters", C + "ch13/1000/", None),
    ("lycan_cloak", "Lycan (cloaked)", "Monsters", C + "ch13/2000/", None),
    ("lycan_mask", "Lycan (masked)", "Monsters", C + "ch13/4000/", None),
    ("soldat", "Soldat", "Monsters", C + "ch03/0600/", None),
]
SKIP = re.compile(r"(_low$|bandage|damage|_vfx|break|destruction|computeskinning|nightvision_off|deadbody)", re.I)
SAFE = re.compile(r"^[a-z0-9_/]+$")

paths, mdf = [], set()
with open(sys.argv[1], encoding="utf-8", errors="replace") as f:
    for line in f:
        m = re.match(r"(?i)^natives/stm/(.+)\.(mesh|mdf2)\.\d+$", line.strip())
        if not m:
            continue
        p = m.group(1).lower()
        if SAFE.match(p):
            (paths.append(p) if m.group(2).lower() == "mesh" else mdf.add(p))
out = ["COOP8_LOOKS = {"]
for key, name, group, folder, keep in LOOKS:
    if folder is None:
        out.append('    { key = "%s", name = "%s", group = "%s" },' % (key, name, group))
        continue
    parts = sorted(p for p in paths if p.startswith(folder) and not SKIP.search(p.split("/")[-1])
                   and (keep is None or re.search(keep, p.split("/")[-1])))
    assert parts, key
    for p in parts:
        assert p in mdf, "no material for " + p
    rel = ", ".join('"%s"' % p[len(folder):] for p in parts)
    out.append('    { key = "%s", name = "%s", group = "%s", dir = "%s",\n      parts = { %s } },' % (key, name, group, folder, rel))
out.append("}")
print("\n".join(out))
