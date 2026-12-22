"""Parse the mod's scripts (syntax) and count each main chunk's locals (Lua allows 200), without a Lua here.
   python -I dev/luacheck.py [files...]      (needs the luaparser package)"""
import glob, os, sys
from concurrent.futures import ProcessPoolExecutor


def check(f):
    from luaparser import ast, astnodes as N
    try:
        t = ast.parse(open(f, encoding="utf-8-sig").read())
    except Exception as e:
        return os.path.basename(f) + ": " + str(e)[:300]
    n = 0
    for s in t.body.body:
        if isinstance(s, N.LocalAssign): n += len(s.targets)
        elif isinstance(s, N.LocalFunction): n += 1
    return (os.path.basename(f) + ": %d locals in the main chunk" % n) if n > 200 else (None, n, os.path.basename(f))


if __name__ == "__main__":
    here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    files = sys.argv[1:] or sorted(glob.glob(here + "/reframework/autorun/*.lua"))
    bad = 0
    with ProcessPoolExecutor(8) as ex:
        for r in ex.map(check, files):
            if isinstance(r, str): bad += 1; print("BAD", r)
            elif r[1] > 180: print(r[2], r[1], "locals")
    print("%d files, %d bad" % (len(files), bad))
    sys.exit(1 if bad else 0)
