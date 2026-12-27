"""split_first.py (dev, REAL SAVES into the two split-screen folders, as split_pack.py): the launcher's start from the package, timed: when each game
answers, and the longest time REFramework's log stood still before that (the launcher gives up after 90 s of it).
    python -I -X utf8 split_first.py [more launcher args]"""
import os, sys, threading, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import split_pack as p, v8bots  # noqa: E402
stop, seen = [], {}


def watch():
    t0 = time.time()
    while not stop:
        for c in "AB":
            d = os.path.dirname(os.path.dirname(v8bots.data_dir(c))); s = seen.setdefault(c, dict(size=-1, at=None, first=None, gaps=[], ready=None))
            try:
                with open(os.path.join(d, "re2_framework_log.txt"), "rb") as f:
                    f.seek(0, 2); n = f.tell()
                if os.path.getmtime(os.path.join(d, "re2_framework_log.txt")) < t0 - 1 and s["first"] is None: continue
            except OSError: continue
            now = time.time()
            if n != s["size"]:
                if s["at"] and now - s["at"] > 3 and not s["ready"]: s["gaps"].append((round(s["at"] - t0), round(now - s["at"], 1)))
                s["size"], s["at"], s["first"] = n, now, s["first"] or now
            try:
                if not s["ready"] and "ready=1" in open(os.path.join(v8bots.data_dir(c), "coop8_split_status.txt")).read() and s["first"]: s["ready"] = now
            except OSError: pass
        time.sleep(0.25)
    for c, s in seen.items():
        print(c, "log from %s s, ready after %s s more, quiet spells before that (at, s): %s" % (s["first"] and round(s["first"] - t0), s["ready"] and round(s["ready"] - s["first"], 1), s["gaps"]))


if __name__ == "__main__":
    th = threading.Thread(target=watch); th.start()
    try: p.do("start;ready;wait 3;dump;leave", *sys.argv[1:])
    finally: stop.append(1); th.join()
