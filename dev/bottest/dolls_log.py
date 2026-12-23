"""dolls_log.py (dev only): both games' lines about the walking doll, by time.  python -I dolls_log.py out.txt"""
import re, sys
o = []
for d, n in (("test2", "A"), ("test", "   B")):
    for l in open(f"C:/RE8-coop-{d}/re2_framework_log.txt", encoding="utf-8", errors="replace"):
        if ("em1800" in l or "ebody" in l or "scene" in l) and not re.search("coop8_check|its body was|put on its line|c102e", l):
            m = re.match(r"\[\S+ (\S+?)\]", l)
            if m:
                o.append((m[1], n, re.sub(r"c10_2_5_EnemySet_02/em1800_SpawnInfo_", "#", l.split("] ", 3)[-1].strip())[:140]))
open(sys.argv[1], "w", encoding="utf-8").write("\n".join(" ".join(x) for x in sorted(o)))
