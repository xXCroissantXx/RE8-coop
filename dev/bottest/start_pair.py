"""start_pair.py: start the two Village bot copies, fully automated, and get both into the game (dev only).

    python -I start_pair.py           stop, prepare, launch, menus, answer "Continue?", wait in game, mute, check link
    python -I start_pair.py --down    stop the copies and check the owner's saves are unchanged

Modelled on Molded Together's RE7 local/bottest/start_pair.py. Village's "Load most recent saved data?" dialog
ignores every scripted answer found so far (NOTES.md), so it gets real keys: Up, Enter, sent to the bot window ONLY
when the owner has been idle for IDLE_NEEDED s. The window is brought to the front for ~2 s and focus is given
back to whatever had it. If the owner touches the keyboard or mouse during that, the attempt is abandoned and
retried at the next idle spell.
"""
import ctypes
import ctypes.wintypes as wt
import json
import os
import re
import shutil
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402

PROJECT = os.path.normpath(os.path.join(HERE, "..", ".."))       # village-coop/
SNIP = os.path.join(HERE, "snip")
STEAM_APP = "steam://rungameid/1196590"
# 2026-11-28: two private test copies (like Molded Together's RE7 instances); the owner's Steam game is left
# alone (its own link stays on 27970 / 27971, these use 27973 / 27974)
COPIES = {"A": {"dir": v8bots.TEST_GAME2, "port": 27973, "peer": 27974},
          "B": {"dir": v8bots.TEST_GAME, "port": 27974, "peer": 27973}}
if v8bots.PAIR2:
    COPIES["A"].update(port=27977, peer=27978); COPIES["B"].update(port=27978, peer=27977)
if "C" in v8bots.COPIES:                   # three games (COOP8_THREE): A is friend 1 of both others
    COPIES["A"]["more"], COPIES["B"]["more"] = [27975], [27975]
    COPIES["C"] = {"dir": v8bots.COPIES["C"], "port": 27975, "peer": 27973, "more": [27974]}
    if os.environ.get("COOP8_HOST_B"):      # (B is the host: over Steam a guest's host is always its friend 1, only friend 1's world is taken)
        COPIES["C"].update(peer=27974, more=[27973])
if "D" in v8bots.COPIES:                   # four (COOP8_FOUR)
    for _c in "ABC":
        COPIES[_c]["more"] = COPIES[_c]["more"] + [27976]
    COPIES["D"] = {"dir": v8bots.COPIES["D"], "port": 27976, "peer": 27973, "more": [27974, 27975]}
IDLE_NEEDED = 60.0
SAVES_BEFORE = os.path.join(HERE, "saves_before2.json" if v8bots.PAIR2 else "saves_before.json")

user32 = ctypes.WinDLL("user32", use_last_error=True)
kernel32 = ctypes.WinDLL("kernel32", use_last_error=True)


def log(msg):
    print(time.strftime("%H:%M:%S ") + msg, flush=True)


# ---- processes -------------------------------------------------------------------------------------------
def copy_pids():
    """{copy: pid} for re8.exe processes running from our two folders."""
    out = subprocess.run(["powershell", "-NoProfile", "-Command",
                          "Get-CimInstance Win32_Process -Filter \"Name='re8.exe'\" | "
                          "ForEach-Object { \"$($_.ProcessId)|$($_.ExecutablePath)\" }"],
                         capture_output=True, text=True).stdout
    found = {}
    for line in out.splitlines():
        if "|" not in line:
            continue
        pid, path = line.split("|", 1)
        for c, info in COPIES.items():
            if path.lower().startswith(info["dir"].lower() + "\\"):
                found[c] = int(pid)
    return found


def stop_copies():
    for c, pid in copy_pids().items():
        log(f"stopping copy {c} (pid {pid})")
        subprocess.run(["taskkill", "/PID", str(pid), "/F"], capture_output=True)
    for _ in range(30):
        if not copy_pids():
            return
        time.sleep(1)


# ---- prepare ---------------------------------------------------------------------------------------------
def set_fw_config(game_dir):
    """REFramework's overlay closed at start (it swallows keys): MenuOpen=false, RememberMenuState=true."""
    p = os.path.join(game_dir, "re2_fw_config.txt")
    lines = []
    if os.path.exists(p):
        with open(p, encoding="utf-8", errors="replace") as f:
            lines = [l.rstrip("\n") for l in f]
    want = {"REFrameworkConfig_MenuOpen": "false", "REFrameworkConfig_RememberMenuState": "true"}
    seen = set()
    for i, l in enumerate(lines):
        k = l.split("=", 1)[0]
        if k in want:
            lines[i] = f"{k}={want[k]}"
            seen.add(k)
    lines += [f"{k}={v}" for k, v in want.items() if k not in seen]
    with open(p, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")


STEAM_BOOKKEEPING = {"remotecache.vdf"}   # Steam's own cloud-sync record: rewritten whenever a copy closes


def take_save_fingerprints():
    with open(SAVES_BEFORE, "w") as f:
        json.dump(v8bots.savehash(), f, indent=1)
    log("save fingerprints taken")


def split_files(c, data, **more):
    """Split screen (coop8_split.lua), only with COOP8_SPLIT="keyboard,pad" (player 1's and player 2's input). Copy A is player 1: an
    ordinary game, as Steam starts it (fresh_split.sh switches split screen on in it). Copy B is player 2: the marker and the helper's
    settings. Without COOP8_SPLIT both are taken away: a copy with a marker saves elsewhere."""
    inputs, player = os.environ.get("COOP8_SPLIT"), "AB".find(c) + 1
    marker, cfg = os.path.join(data, "coop8_split_copy.txt"), os.path.join(data, "coop8_split.txt")
    if not inputs or player != 2:
        for p in [marker, cfg] + [os.path.join(data, f"coop8_split_{n}.txt") for n in ("status", "want", "helper")]:     # (never "before": what player 1's game has to be put back to)
            if os.path.exists(p):
                os.remove(p)
        return
    t = {"v": 1, "player": player, "players": 2, "inputs": inputs, "fps": 60, "light": 0, "sound": "p1", "time": int(time.time())}
    t.update(more)
    with open(cfg + ".tmp", "w") as f:
        f.write("".join(f"{k}={v}\n" for k, v in t.items()) + "end=1\n")
    os.replace(cfg + ".tmp", cfg)
    with open(marker, "w") as f:
        f.write(f"player={player}\n")


def prepare(only=None):
    # only="A" or "B": that copy alone (rejoin.py; 2026-11-28 preparing both rewrote the running copy's CoopNet.cs,
    # REFramework reloaded its plugin mid-game and the restarted copy's first events were lost)
    # The owner's saves are fingerprinted whenever a session of copies starts (every start script prepares; before
    # 2026-11-30 only start_pair.py did, and --down compared with a day-old fingerprint: "SAVES CHANGED" for the owner's
    # own play since)
    if not copy_pids():
        take_save_fingerprints()
    for c, info in COPIES.items():
        if only and c != only:
            continue
        rf = os.path.join(info["dir"], "reframework")
        for sub in ("autorun", "data", os.path.join("plugins", "source")):
            os.makedirs(os.path.join(rf, sub), exist_ok=True)
        for src in (os.path.join(PROJECT, "dev", "coop8_dev.lua"), os.path.join(PROJECT, "dev", "coop8_saveguard.lua"),
                    os.path.join(PROJECT, "dev", "coop8_flowtrace.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_a_slots.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_ghost.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_story.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_enemies.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_world.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_gimmicks.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_revive.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_menu.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_weapons.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_items.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_join.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_goals.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_carry.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_mech.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_cores.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_areas.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_press.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_tough.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_hide.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_results.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_vote.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_badges.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_split.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_gamemenu.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_lobby.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_pausemenu.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_stage.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_lobbyui.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_lobbyscene.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_rose.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_mercs.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_lift.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_rocket.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_blast.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_kit.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_marker.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_pace.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_check.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_hostworld.lua"),
                    os.path.join(PROJECT, "reframework", "autorun", "coop8_coopsave.lua")):
            shutil.copy2(src, os.path.join(rf, "autorun"))
        shutil.copy2(os.path.join(PROJECT, "reframework", "plugins", "source", "CoopNet.cs"),
                     os.path.join(rf, "plugins", "source"))
        os.makedirs(os.path.join(rf, "data", "coop8"), exist_ok=True)
        for fn in ("view_fps.png", "view_tps.png"):          # the lobby's view icons (coop8_lobbyui.lua)
            shutil.copy2(os.path.join(PROJECT, "reframework", "data", "coop8", fn), os.path.join(rf, "data", "coop8"))
        if c == "B":
            shutil.copy2(os.path.join(PROJECT, "dev", "coop8_typefind.cs"), os.path.join(rf, "plugins", "source"))
        stale = os.path.join(rf, "autorun", "coop8_probe.lua")
        if os.path.exists(stale):
            os.remove(stale)
        data = os.path.join(rf, "data")
        for fn in ("coop8_run.lua", "coop8_run_out.txt", "coop8_req.lua", "coop8_resp.txt", "coopnet_rx.txt",
                   "coopnet_tx.txt", "coop8_load.txt", "coop8_menu.txt", "coopnet_ev_out.txt", "coop8_flow_log.txt"):
            p = os.path.join(data, fn)
            if os.path.exists(p):
                os.remove(p)
        split_files(c, data)
        with open(os.path.join(data, "coop8_nosave.txt"), "w") as f:
            f.write("bot run: saving blocked\n")
        cfg = {"mode": "udp", "bindHost": "127.0.0.1", "localPort": info["port"], "peerHost": "127.0.0.1",
               "peerPort": info["peer"], "sendHz": 30, "peerSteamId": "", "steamChannel": 7}
        if info.get("more"):
            cfg["peerPorts"] = info["more"]
        if os.environ.get("COOP8_SPLIT") and c in "AB":
            cfg = {"mode": "steam", "peerSteamId": "", "sendHz": 30, "steamChannel": 7} if c == "A" else \
                {"mode": "local", "localPlayer": 2, "sendHz": 30, "steamChannel": 7}
        # a bad connection on the test link (CoopNet.cs udpSim): COOP8_UDPSIM="<latency ms>,<jitter ms>,<loss %>"
        sim = os.environ.get("COOP8_UDPSIM", "")
        if sim:
            lat, jit, loss = (float(x) for x in sim.split(","))
            cfg.update({"udpSim": True, "simLatencyMs": lat, "simJitterMs": jit, "simLossPct": loss})
        with open(os.path.join(data, "coopnet_config.json"), "w", encoding="utf-8") as f:
            json.dump(cfg, f, indent=2)
        set_fw_config(info["dir"])
        log(f"copy {c} prepared (udp {info['port']} -> {info['peer']}, saving blocked)")


# ---- bridge helpers --------------------------------------------------------------------------------------
def snip(name, prefix=""):
    with open(os.path.join(SNIP, name), encoding="utf-8") as f:
        return prefix + f.read().lstrip("﻿")


def lua(c, code, timeout=10):
    ok, text = v8bots.lua(c, code, timeout)
    return text if ok else ("ERR " + text)


def gui_list(c):
    return lua(c, snip("gui_list.lua"), 5)


def wait_gui(c, name, timeout):
    end = time.time() + timeout
    while time.time() < end:
        if name in gui_list(c):
            return True
        time.sleep(2)
    return False


def gui_call(c, gtype, method):
    return lua(c, snip("gui_call.lua", f'GUI_TYPE = "{gtype}" GUI_METHOD = "{method}"\n'))


def where(c):
    return lua(c, snip("where.lua"), 5)


def in_game(c):
    w = where(c)
    return "pl1000" in w and "pos=0.00 0.00 0.00" not in w, w


def dialog_selected(c):
    """The dialog list's cursor (0 = Yes). The list follows the mouse (MouseSelectType 1, UseFocus): run 2026-11-26
    pressed Up, the pointer over 'No' snapped the cursor back, and every attempt failed."""
    m = re.search(r"get_CursorIndex=(\d+)", lua(c, snip("dlg_cursor.lua"), 5))
    return int(m.group(1)) if m else None


# ---- idle-gated keys -------------------------------------------------------------------------------------
class LASTINPUTINFO(ctypes.Structure):
    _fields_ = [("cbSize", wt.UINT), ("dwTime", wt.DWORD)]


def idle_seconds():
    lii = LASTINPUTINFO()
    lii.cbSize = ctypes.sizeof(lii)
    user32.GetLastInputInfo(ctypes.byref(lii))
    return (kernel32.GetTickCount() - lii.dwTime) / 1000.0


def window_of(pid):
    found = []
    PROC = ctypes.WINFUNCTYPE(wt.BOOL, wt.HWND, wt.LPARAM)

    def cb(hwnd, _):
        wpid = wt.DWORD()
        user32.GetWindowThreadProcessId(hwnd, ctypes.byref(wpid))
        if wpid.value == pid and user32.IsWindowVisible(hwnd):
            buf = ctypes.create_unicode_buffer(256)
            user32.GetWindowTextW(hwnd, buf, 256)
            if "Village" in buf.value:
                found.append(hwnd)
        return True
    user32.EnumWindows(PROC(cb), 0)
    return found[0] if found else None


def bring_to_front(hwnd):
    fg = user32.GetForegroundWindow()
    me = kernel32.GetCurrentThreadId()
    other = user32.GetWindowThreadProcessId(fg, None)
    user32.AttachThreadInput(me, other, True)
    user32.ShowWindow(hwnd, 9)              # SW_RESTORE
    user32.BringWindowToTop(hwnd)
    user32.SetForegroundWindow(hwnd)
    user32.AttachThreadInput(me, other, False)
    time.sleep(0.4)
    return user32.GetForegroundWindow() == hwnd


def tap(scan, extended=False):
    KEYEVENTF_EXTENDEDKEY, KEYEVENTF_KEYUP, KEYEVENTF_SCANCODE = 1, 2, 8
    flags = KEYEVENTF_SCANCODE | (KEYEVENTF_EXTENDEDKEY if extended else 0)
    user32.keybd_event(0, scan, flags, 0)
    time.sleep(0.06)
    user32.keybd_event(0, scan, flags | KEYEVENTF_KEYUP, 0)
    time.sleep(0.3)


SC_UP, SC_ENTER = 0x48, 0x1C


def answer_yes(c, pid, deadline):
    """Select Yes (index 0) and confirm, with real keys, only while the owner is idle."""
    while time.time() < deadline:
        # Already answered (by the owner's own click, or a load already under way): stop. Without this the loop
        # kept bringing a copy that was already in the game to the front and pressing Up / Enter in it every
        # minute ("cursor=None" forever, 2026-11-28).
        if "GUIDialog" not in gui_list(c) or in_game(c)[0]:
            log(f"copy {c}: the dialog is gone (answered already)")
            return True
        if idle_seconds() < IDLE_NEEDED:
            time.sleep(5)
            continue
        hwnd = window_of(pid)
        if not hwnd:
            log(f"copy {c}: window not found")
            return False
        prev = user32.GetForegroundWindow()
        pt = wt.POINT()
        user32.GetCursorPos(ctypes.byref(pt))
        rect = wt.RECT()
        user32.GetWindowRect(hwnd, ctypes.byref(rect))
        idle_before = idle_seconds()
        try:
            if not bring_to_front(hwnd):
                log(f"copy {c}: couldn't bring the window to the front; retrying")
                time.sleep(5)
                continue
            # pointer onto the window's title bar, off the dialog's buttons (the list follows the mouse)
            user32.SetCursorPos(rect.left + 120, rect.top + 12)
            time.sleep(0.3)
            if dialog_selected(c) != 0:
                tap(SC_UP, extended=True)
            sel = dialog_selected(c)
            if sel is None and ("GUIDialog" not in gui_list(c) or in_game(c)[0]):
                log(f"copy {c}: the dialog is gone (answered already)")
                return True
            if sel != 0:
                log(f"copy {c}: 'Yes' not selected after Up (cursor={sel}); retrying")
                continue
            tap(SC_ENTER)
        finally:
            user32.SetCursorPos(pt.x, pt.y)
            if prev and prev != hwnd:
                bring_to_front(prev)
        if wait_gui(c, "GUISceneLoading", 10) or "GUIDialog" not in gui_list(c):
            log(f"copy {c}: answered Yes (owner idle {idle_before:.0f} s)")
            return True
        log(f"copy {c}: the dialog didn't take the keys; retrying")
    return False


SC_F = 0x21


def on_fscreen(c):
    return lua(c, snip("fscreen.lua"), 5).startswith("FSCREEN")


def transition_running(c):
    return lua(c, 'local s = sdk.get_managed_singleton("app.SceneTransitionManager") '
                  'return tostring(s and s:call("get_isRunningTransition"))', 5).strip() == "true"


def press_continue(c, pid, deadline):
    """After a load Village waits on "F to continue" (GUISceneLoading drawn, transition at MainLoopNo 12, player
    not placed; seen 2026-11-26). Press F there, only while the owner is idle; never once the player is in the
    game (F is "interact")."""
    while time.time() < deadline:
        ok, _ = in_game(c)
        fscreen = on_fscreen(c)
        # (first person: placed while the loading screens are still up, 2026-11-29): in only once no transition runs
        if ok and not fscreen and not transition_running(c):
            return True
        if not fscreen:
            time.sleep(3)          # still loading
            continue
        if idle_seconds() < IDLE_NEEDED:
            time.sleep(5)
            continue
        hwnd = window_of(pid)
        if not hwnd:
            log(f"copy {c}: window not found")
            return False
        prev = user32.GetForegroundWindow()
        pt = wt.POINT()
        user32.GetCursorPos(ctypes.byref(pt))
        rect = wt.RECT()
        user32.GetWindowRect(hwnd, ctypes.byref(rect))
        try:
            if not bring_to_front(hwnd):
                time.sleep(5)
                continue
            user32.SetCursorPos(rect.left + 120, rect.top + 12)
            time.sleep(0.2)
            if on_fscreen(c):          # check again right before the key
                tap(SC_F)
                log(f"copy {c}: pressed F on the continue screen")
        finally:
            user32.SetCursorPos(pt.x, pt.y)
            if prev and prev != hwnd:
                bring_to_front(prev)
        end = time.time() + 20
        while time.time() < end and on_fscreen(c):
            time.sleep(2)
    return in_game(c)[0]


def finish(pids):
    for c in ("A", "B"):
        ok = press_continue(c, pids[c], time.time() + 3 * 3600)
        log(f"copy {c}: {'in the game' if ok else 'NOT in the game'}: {where(c).strip()}")
        if not ok:
            return 1
    mute()   # the game can open its sound again during the load
    end = time.time() + 120
    while time.time() < end:
        a, b = v8bots.read_status("A"), v8bots.read_status("B")
        if a.get("recv", "0") not in ("0", None) and b.get("recv", "0") not in ("0", None):
            break
        time.sleep(3)
    for c in ("A", "B"):
        log(f"copy {c} link: {status(c)}")
    return 0


# ---- main ------------------------------------------------------------------------------------------------
def mute():
    r = subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File",
                        os.path.join(HERE, "mute_bots.ps1")], capture_output=True, text=True)
    log((r.stdout or r.stderr).strip())


def status(c):
    st = v8bots.read_status(c)
    return f"mode={st.get('mode')} sent={st.get('sent')} recv={st.get('recv')} bad={st.get('bad')}"


def down():
    stop_copies()
    if os.path.exists(SAVES_BEFORE):
        with open(SAVES_BEFORE) as f:
            before = json.load(f)
        after = v8bots.savehash()
        changed = [k for k in set(before) | set(after)
                   if before.get(k) != after.get(k) and os.path.basename(k) not in STEAM_BOOKKEEPING]
        log("saves unchanged" if not changed else f"SAVES CHANGED: {changed}")
        return 1 if changed else 0
    return 0


def main(argv):
    if "--down" in argv:
        return down()
    if "--resume" in argv:     # copies already running and past the Continue dialog
        pids = copy_pids()
        if len(pids) != 2:
            log(f"--resume: copies running: {pids}")
            return 1
        return finish(pids)
    stop_copies()
    prepare()                    # copies stopped: takes the save fingerprints

    # copy A is a test copy too now: started from its own re8.exe like copy B (not through Steam)
    DETACHED_PROCESS0, CREATE_NEW_PROCESS_GROUP0 = 0x00000008, 0x00000200
    subprocess.Popen([os.path.join(COPIES["A"]["dir"], "re8.exe")], cwd=COPIES["A"]["dir"], close_fds=True,
                     creationflags=DETACHED_PROCESS0 | CREATE_NEW_PROCESS_GROUP0)
    for _ in range(60):
        if "A" in copy_pids():
            break
        time.sleep(2)
    time.sleep(15)
    # Detached and out of the runner's job object: stopping this runner (a background task's whole process tree)
    # took copy B down twice on 2026-11-26, detached or not. Breakaway only if the job allows it.
    DETACHED_PROCESS, CREATE_NEW_PROCESS_GROUP, CREATE_BREAKAWAY_FROM_JOB = 0x00000008, 0x00000200, 0x01000000
    exe, cwd = os.path.join(COPIES["B"]["dir"], "re8.exe"), COPIES["B"]["dir"]
    try:
        subprocess.Popen([exe], cwd=cwd, close_fds=True,
                         creationflags=DETACHED_PROCESS | CREATE_NEW_PROCESS_GROUP | CREATE_BREAKAWAY_FROM_JOB)
        log("copy B started outside the runner's job")
    except OSError as e:
        log(f"copy B: breakaway refused ({e}); started detached only")
        subprocess.Popen([exe], cwd=cwd, close_fds=True, creationflags=DETACHED_PROCESS | CREATE_NEW_PROCESS_GROUP)
    pids = {}
    for _ in range(60):
        pids = copy_pids()
        if len(pids) == 2:
            break
        time.sleep(2)
    log(f"copies running: {pids}")
    if len(pids) != 2:
        return 1

    for c in ("A", "B"):
        if not wait_gui(c, "GUITitle", 300):
            log(f"copy {c}: no title screen after 300 s")
            return 1
        log(f"copy {c}: title screen")
    mute()

    for c in ("A", "B"):
        # the title screen sometimes ignores the first call (2026-11-27: copy B twice): ask again until it opens
        for attempt in range(6):
            gui_call(c, "app.GUITitle", "onMainMenu")
            if wait_gui(c, "GUIMainMenu", 15):
                break
        else:
            log(f"copy {c}: main menu didn't open")
            return 1
        for attempt in range(6):
            gui_call(c, "app.GUIMainMenu", "onContinue")
            if wait_gui(c, "GUIDialog", 12):
                break
        else:
            log(f"copy {c}: Continue dialog didn't open")
            return 1
        log(f"copy {c}: 'Load most recent saved data?' open; waiting for the owner to be idle {IDLE_NEEDED:.0f} s")
        if not answer_yes(c, pids[c], time.time() + 3 * 3600):
            log(f"copy {c}: couldn't answer the dialog")
            return 1

    return finish(pids)


if __name__ == "__main__":
    sys.exit(main(sys.argv))
