"""t_look_e2e.py (dev test, two bots): a character picked in one game is what the other game's copy of that player
wears, and picking Ethan again takes it off there.

    python -I t_look_e2e.py      (bots A and B linked, in play; B picks, A's copy of B's body is looked at)

PASS: within WAIT s of B picking Heisenberg (coop8_set_look), A's body of B is dressed as Heisenberg (every part);
within WAIT s of B picking its old character again, A's is back to that one.
"""
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402

WAIT = 12.0


def lua(c, code):
    ok, r = v8bots.lua(c, code, 15)
    return str(r) if ok else "ERROR " + str(r)


def state_a():
    return lua("A", "local s = coop8_ghost_look_state and coop8_ghost_look_state() "
                    "if not s then return 'none' end return tostring(s.key) .. ' ' .. tostring(s.dressed) .. ' ' .. #s.objs")


def wait_a(want):
    end = time.time() + WAIT
    st = state_a()
    while time.time() < end:
        st = state_a()
        if st == want:
            return True, st
        time.sleep(0.5)
    return False, st


def main():
    if "true" not in lua("A", "return tostring(coop8_ghost_body ~= nil and coop8_ghost_body() ~= nil)"):
        print("SKIP setup: no body of B in A's game")
        return 0
    before = lua("B", "return coop8_my_look or 'ethan'")
    pick = "luiza" if before == "heisenberg" else "heisenberg"
    n = lua("A", "return #coop8_look_by_key('%s').parts" % pick)
    lua("B", "coop8_set_look('%s') return 1" % pick)
    ok1, st1 = wait_a("%s true %s" % (pick, n))
    lua("B", "coop8_set_look('%s') return 1" % before)
    back = "ethan false 0" if before == "ethan" else None
    if back is None:
        back = "%s true %s" % (before, lua("A", "return #coop8_look_by_key('%s').parts" % before))
    ok2, st2 = wait_a(back)
    ok = ok1 and ok2
    print(("PASS" if ok else "FAIL") + ": B picked %s -> A's body of B: %s (want '%s true %s'); B back to %s -> A: %s (want '%s')"
          % (pick, st1, pick, n, before, st2, back))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
