"""v8bots.py: two-copy bot harness for village-coop (dev only, never shipped).

Copy A = TEST_GAME2, copy B = TEST_GAME (COPIES below: private test copies; the owner's Steam install has not been a
bot since 2026-11-28). Each runs REFramework with the dev bridge
(coop8_dev.lua): we write reframework/data/coop8_req.lua with "--id <n>" and wait for coop8_resp.txt.

Usage (python -I v8bots.py <command>):
  status            plugin status, player position, save guard of both copies
  lua A|B <code>    run Lua in one copy, print the result
  savehash          SHA-256 of every file in the Steam save folder (compare before/after a run)
"""
import hashlib
import json
import os
import sys
import time

STEAM_GAME = r"C:\Program Files (x86)\Steam\steamapps\common\Resident Evil Village BIOHAZARD VILLAGE"
TEST_GAME = r"C:\RE8-coop-test"
TEST_GAME2 = r"C:\RE8-coop-test2"
# 2026-11-28: both copies are private test copies; the owner's Steam install (STEAM_GAME) is not a bot any more
if os.environ.get("COOP8_PACK"):             # the split-screen launcher's own two copies (split_pack.py)
    TEST_GAME2 = r"C:\RE8-split-test\Resident Evil Village BIOHAZARD VILLAGE"      # (player 1's own game, and player 2's copy)
    TEST_GAME = TEST_GAME2 + " - split screen player 2"
PAIR2 = bool(os.environ.get("COOP8_PAIR2"))      # a second pair of its own at the same time (2026-12-29): copies 3 and 4 stand in for A and B, linked to each other only
if PAIR2:
    TEST_GAME2, TEST_GAME = r"C:\RE8-coop-test3", r"C:\RE8-coop-test4"
COPIES = {"A": TEST_GAME2, "B": TEST_GAME}
if os.environ.get("COOP8_THREE") or os.environ.get("COOP8_FOUR"):          # a third game (2026-12-22, parties of up to 4: three.sh)
    COPIES["C"] = r"C:\RE8-coop-test3"
if os.environ.get("COOP8_FOUR"):           # and a fourth (2026-12-23: four.sh)
    COPIES["D"] = r"C:\RE8-coop-test4"
STEAM_USERDATA = r"C:\Program Files (x86)\Steam\userdata"


def data_dir(copy):
    return os.path.join(COPIES[copy], "reframework", "data")


_next_id = [int(time.time() * 1000) % 10_000_000]


def lua(copy, code, timeout=15.0):
    """Run Lua in a copy through the bridge; returns (ok, text)."""
    _next_id[0] += 1
    rid = str(_next_id[0])
    d = data_dir(copy)
    req = os.path.join(d, "coop8_req.lua")
    resp = os.path.join(d, "coop8_resp.txt")
    tmp = req + ".tmp"
    with open(tmp, "w", encoding="utf-8", newline="\n") as f:
        f.write(f"--id {rid}\n{code}\n")
    for attempt in range(40):          # the game may be reading the last request this very moment
        try:
            os.replace(tmp, req)
            break
        except PermissionError:
            time.sleep(0.05)
    end = time.time() + timeout
    while time.time() < end:
        try:
            with open(resp, encoding="utf-8", errors="replace") as f:
                text = f.read()
            if text.startswith(f"id {rid}\n"):
                rest = text.split("\n", 2)
                return rest[1] == "OK", rest[2] if len(rest) > 2 else ""
        except OSError:
            pass
        time.sleep(0.05)
    return False, f"timeout after {timeout}s (copy {copy} not running, or the bridge isn't loaded)"


def read_status(copy):
    # CoopNet rewrites the file every second (a temp file renamed over it): a read at that moment fails or comes up
    # empty, so try again for up to 0.5 s (2026-12-02: a test's report missed bot A's numbers that way)
    p = os.path.join(data_dir(copy), "coopnet_status.txt")
    for attempt in range(10):
        try:
            with open(p, encoding="utf-8", errors="replace") as f:
                st = dict(line.split("=", 1) for line in f.read().splitlines() if "=" in line)
            if st:
                return st
        except OSError:
            pass
        time.sleep(0.05)
    return {}


def savehash():
    out = {}
    for acct in os.listdir(STEAM_USERDATA):
        root = os.path.join(STEAM_USERDATA, acct, "1196590")
        if not os.path.isdir(root):
            continue
        for dp, _, files in os.walk(root):
            for fn in files:
                p = os.path.join(dp, fn)
                with open(p, "rb") as f:
                    out[os.path.relpath(p, root)] = hashlib.sha256(f.read()).hexdigest()
    return out


PLAYER_LUA = """
local p = sdk.get_managed_singleton("app.PropsManager")
local go = p and p:get_field("<Player>k__BackingField")
if not go then return "no player" end
local v = go:call("get_Transform"):call("get_Position")
return string.format("%s %.2f %.2f %.2f", go:call("get_Name"), v.x, v.y, v.z)
"""


def main(argv):
    cmd = argv[1] if len(argv) > 1 else "status"
    if cmd == "status":
        for c in COPIES:
            st = read_status(c)
            ok, pos = lua(c, PLAYER_LUA, timeout=3)
            guard = ""
            try:
                with open(os.path.join(data_dir(c), "coop8_saveguard.txt"), encoding="utf-8") as f:
                    guard = f.read().replace("\n", " ").strip()
            except OSError:
                pass
            print(f"{c}: mode={st.get('mode')} state={st.get('state')} sent={st.get('sent')} recv={st.get('recv')} "
                  f"player={pos if ok else '-'} guard=[{guard}]")
    elif cmd == "lua":
        code = argv[3]
        if code.startswith("@"):   # multi-line Lua from a file (Windows mangles newlines in arguments)
            with open(code[1:], encoding="utf-8") as f:
                code = f.read()
        timeout = float(argv[4]) if len(argv) > 4 else 15.0
        targets = ["A", "B"] if argv[2] == "AB" else [argv[2]]
        for t in targets:
            ok, text = lua(t, code, timeout)
            print(f"[{t}] " + ("OK" if ok else "ERR"))
            print(text)
        return 0
        print("OK" if ok else "ERR")
        print(text)
    elif cmd == "savehash":
        print(json.dumps(savehash(), indent=1))
    else:
        print(__doc__)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
