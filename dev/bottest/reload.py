"""reload.py (dev only): put the repo's current copy of shipped scripts into a running bot copy and run them there.

    python -I reload.py A|B|AB ghost weapons ...      (coop8_<name>.lua; never the dev scripts: no generation guard)

Each shipped script retires its previous copy's callbacks (coop8_<name>_gen), so running it again is a reload.
"""
import os, shutil, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402

SHIPPED = os.path.normpath(os.path.join(HERE, "..", "..", "reframework", "autorun"))


def main(argv):
    copies = ["A", "B"] if argv[1] == "AB" else [argv[1]]
    for c in copies:
        for n in argv[2:]:
            src = os.path.join(SHIPPED, f"coop8_{n}.lua")
            shutil.copy2(src, os.path.join(v8bots.COPIES[c], "reframework", "autorun"))
            with open(src, encoding="utf-8") as f:
                code = f.read()
            ok, r = v8bots.lua(c, code + "\nreturn 'reloaded " + n + "'", 30)
            print(c, n, ok, r)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
