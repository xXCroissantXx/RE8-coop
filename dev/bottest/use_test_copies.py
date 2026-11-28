"""use_test_copies.py (dev only, run once): point the bot tools at the two private test copies.

Before: copy A = the owner's Steam install (a bot during tests), copy B = C:\\RE8-coop-test.
After:  copy A = C:\\RE8-coop-test2, copy B = C:\\RE8-coop-test; both started from their own re8.exe, linked on
udp 27973 <-> 27974 (the owner's game keeps 27970 / 27971 and talks to neither); the mute script mutes only them.
The owner's game is never started, stopped, muted or driven by the tools any more.
"""
import io, os
HERE = os.path.dirname(os.path.abspath(__file__))


def patch(name, pairs):
    p = os.path.join(HERE, name)
    s = io.open(p, encoding="utf-8", newline="").read()
    for old, new in pairs:
        if new in s:
            continue
        assert old in s, f"{name}: {old[:60]!r} not found"
        s = s.replace(old, new, 1)
    io.open(p, "w", encoding="utf-8", newline="").write(s)
    print(f"{name}: patched")


patch("v8bots.py", [
    ('COPIES = {"A": STEAM_GAME, "B": TEST_GAME}',
     'TEST_GAME2 = r"C:\\RE8-coop-test2"\n'
     '# 2026-11-28: both copies are private test copies; the owner\'s Steam install (STEAM_GAME) is not a bot any more\n'
     'COPIES = {"A": TEST_GAME2, "B": TEST_GAME}'),
])
patch("start_pair.py", [
    ('COPIES = {"A": {"dir": v8bots.STEAM_GAME, "port": 27970, "peer": 27971},\n'
     '          "B": {"dir": v8bots.TEST_GAME, "port": 27971, "peer": 27970}}',
     '# 2026-11-28: two private test copies (like Molded Together\'s RE7 instances); the owner\'s Steam game is left\n'
     '# alone (its own link stays on 27970 / 27971, these use 27973 / 27974)\n'
     'COPIES = {"A": {"dir": v8bots.TEST_GAME2, "port": 27973, "peer": 27974},\n'
     '          "B": {"dir": v8bots.TEST_GAME, "port": 27974, "peer": 27973}}'),
    ('    os.startfile(STEAM_APP)\n    for _ in range(60):\n        if "A" in copy_pids():\n            break\n        time.sleep(2)\n    time.sleep(15)\n',
     '    # copy A is a test copy too now: started from its own re8.exe like copy B (not through Steam)\n'
     '    DETACHED_PROCESS0, CREATE_NEW_PROCESS_GROUP0 = 0x00000008, 0x00000200\n'
     '    subprocess.Popen([os.path.join(COPIES["A"]["dir"], "re8.exe")], cwd=COPIES["A"]["dir"], close_fds=True,\n'
     '                     creationflags=DETACHED_PROCESS0 | CREATE_NEW_PROCESS_GROUP0)\n'
     '    for _ in range(60):\n        if "A" in copy_pids():\n            break\n        time.sleep(2)\n    time.sleep(15)\n'),
])
patch("mute_bots.ps1", [
    ("$roots = @('c:\\program files (x86)\\steam\\steamapps\\common\\resident evil village biohazard village\\', 'c:\\re8-coop-test\\')",
     "$roots = @('c:\\re8-coop-test2\\', 'c:\\re8-coop-test\\')   # 2026-11-28: copy A is C:\\RE8-coop-test2 (the owner's game is never muted)"),
])
print("done: copy A = C:\\RE8-coop-test2, copy B = C:\\RE8-coop-test")
