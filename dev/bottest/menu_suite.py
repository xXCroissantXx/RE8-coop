"""menu_suite.py (dev only): the main menu / Co-op checks in one go, on ONE bot copy that is fresh at the main menu
(python -I title_only.py B first: a list another test changed, such as t_nosave.py's, makes these fail).

    python -I menu_suite.py B [keys|nokeys]      (keys: only part 1, which waits for the owner to be idle; nokeys: the rest)

1. the real mouse and keys (keys and clicks only to that copy's window, only after the owner has been idle; see
   botkeys.py): t_coop_reopen.py (TCR1-8), t_gamemenu_input.py (TGI 5);
2. 300 page / list cycles (snip/t_gamemenu_stress.lua);
3. the Lua checks: t_quick_join, t_cursor_keep, t_f9_session, t_session_menu stages 1-3, t_review_lobby stages 1-2.
Prints each result and "MENU SUITE n/m".
"""
import os, re, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
import run_tests  # noqa: E402


def snip(name):
    with open(os.path.join(HERE, "snip", name + ".lua"), encoding="utf-8") as f:
        return f.read()


def main(c, part=""):
    rows = []

    def note(name, ok, detail):
        rows.append(ok)
        print(("PASS " if ok else "FAIL ") + name + ": " + detail, flush=True)

    # 1. real input
    for script, tag in (("t_coop_reopen.py", "TCR"), ("t_gamemenu_input.py", "TGI")) if part != "nokeys" else ():
        out = subprocess.run([sys.executable, "-I", os.path.join(HERE, script), c], capture_output=True, text=True,
                             timeout=900).stdout
        m = re.search(tag + r" (\d+)/(\d+)", out)
        fails = [l for l in out.splitlines() if l.startswith("FAIL")]
        note(script, bool(m) and m.group(1) == m.group(2), (m.group(0) if m else "no result") +
             ("; " + " | ".join(fails) if fails else ""))
        time.sleep(3)
    if part == "keys":
        print(f"MENU SUITE {sum(rows)}/{len(rows)}", flush=True)
        return 0 if all(rows) else 1
    # 2. stress
    v8bots.lua(c, "GMS_CYCLES = 300 return 1")
    ok, r = v8bots.lua(c, snip("t_gamemenu_stress"), 30)
    res = str(r)
    done = re.compile(r"^(TGS )?(PASS|FAIL|SKIP)")          # its result reads "TGS PASS: ..." / "TGS FAIL: ..."
    end = time.time() + 900
    while time.time() < end and not done.match(res):
        time.sleep(3)
        ok, r = v8bots.lua(c, "return tostring(TGS_RUN and TGS_RUN.result)", 10)
        if ok and str(r) not in ("nil", "false"):
            res = str(r)
    m = done.match(res)
    note("t_gamemenu_stress (300)", bool(m) and m.group(2) == "PASS", res)
    time.sleep(2)
    # 3. Lua checks
    for name, glob, wait in (("t_quick_join", "TQJ", 8), ("t_left_ready", "TLR", 6), ("t_cursor_keep", None, 0), ("t_f9_session", None, 0)):
        r = run_tests.run(c, name, glob, wait, None)
        note(name, r.startswith("PASS") or " PASS" in r[:12], r)
        time.sleep(1)
    for stage in (1, 2, 3):
        v8bots.lua(c, f"TSM_STAGE = {stage} return 1")
        ok, r = v8bots.lua(c, snip("t_session_menu"), 30)
        note(f"t_session_menu {stage}", f"TSM {stage} PASS" in str(r), str(r))
        time.sleep(1.2)
    for stage, pause in ((1, 12.5), (2, 0)):
        v8bots.lua(c, f"TRL_STAGE = {stage} return 1")
        ok, r = v8bots.lua(c, snip("t_review_lobby"), 30)
        note(f"t_review_lobby {stage}", f"TRL {stage} PASS" in str(r), str(r))
        time.sleep(pause)
    v8bots.lua(c, "TSM_STAGE, TRL_STAGE, GMS_CYCLES = nil, nil, nil return 1")
    print(f"MENU SUITE {sum(rows)}/{len(rows)}", flush=True)
    return 0 if all(rows) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "B", sys.argv[2] if len(sys.argv) > 2 else ""))
