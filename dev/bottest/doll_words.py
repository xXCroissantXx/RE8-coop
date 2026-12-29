"""doll_words.py <logs...> (dev): how often a game said a spot for Rose's doll and, within 0.3 s, another one (the spot she had just left;
review 2026-12-29), and how often the other game then took her there. One line a log, the total last."""
import glob, re, sys
tot = logs = 0
for f in sorted(x for a in sys.argv[1:] for x in glob.glob(a)):
    last, n, ex = None, 0, ""
    for l in open(f, encoding="utf-8", errors="replace"):
        m = re.search(r"(\d\d):(\d\d):(\d\d\.\d+)\].*sent: espawn (\S*/em1800_SpawnInfo_\d+)", l)
        if not m: continue
        t = int(m[1]) * 3600 + int(m[2]) * 60 + float(m[3])
        if last and last[1] != m[4] and t - last[0] < .3: n += 1; ex = ex or f"{last[1][-3:]} then {m[4][-3:]} after {1000 * (t - last[0]):.0f} ms"
        last = (t, m[4])
    logs += 1; tot += n
    if n: print(f, n, ex)
print("logs", logs, "double words", tot)
