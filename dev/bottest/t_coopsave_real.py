"""t_coopsave_real.py (dev test): ONE REAL SAVE, to slot 20. Run it only with the owner's yes for this very run:
    python -I t_coopsave_real.py --owner-said-yes <backup folder>
Every save is copied first. Copy A alone may write, slot 20 alone (snip/only20.lua), once; each restart of it has the normal guard
on again. At the end slot 20 is deleted while A still runs (so Steam sees it go), and every other save must hash the same.
Both copies must be running, linked and in play (start_pair.py)."""
import hashlib, os, shutil, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hwlib import *  # noqa: F401,F403
import load_slot, title_only
from t_hostworld_menu_lib import FAKE, to_menu  # noqa: E402

DATA = v8bots.data_dir("A")
AUTORUN = os.path.join(v8bots.COPIES["A"], "reframework", "autorun")
MINE = ("coop8_coopsaves.txt", "coop8_coopsaves_backup.txt", "coop8_coopsave_now.txt", "coop8_coopsave_pending.txt", "coop8_kit.txt", "coop8_kit_runs.txt", "coop8_kit_slot20.txt")
ST = "local C = coop8_coopsave return tostring(C.coop) .. ' ' .. tostring(C.slot) .. ' ' .. tostring(C.alone)"
MONEY = INV + "local i = INV(sdk.get_managed_singleton('app.InventoryManager')) return tostring(i and i:call('getMoney'))"
POINT = "local c, s = coop8_coopsave_point() return tostring(c) .. ' ' .. tostring(s)"
STAMP = "local s = coop8_coopsave_stamps() return s and tostring(s[20]) or 'unread'"
LISTED = "local e = coop8_coopsave_parse(fs.read('coop8_coopsaves.txt'))[20] return e and tostring(e.stamp) or 'no'"


def folder():
    for acct in os.listdir(v8bots.STEAM_USERDATA):
        p = os.path.join(v8bots.STEAM_USERDATA, acct, "1196590", "remote", "win64_save")
        if os.path.isdir(p):
            return p
    raise SystemExit("no save folder")


def hashes(d):
    return {f: hashlib.sha256(open(os.path.join(d, f), "rb").read()).hexdigest() for f in sorted(os.listdir(d))}


def game_count():
    out = subprocess.run(["tasklist", "/FI", "IMAGENAME eq re8.exe", "/NH", "/FO", "CSV"], capture_output=True, text=True).stdout
    return out.lower().count('"re8.exe"')


def ask_save(slot):
    """the game's own save call, in its update. 'auto': as a checkpoint does"""
    call = ("h:get_method('StartSaveAuto(System.Object)'):call(nil, nil)" if slot == "auto" else
            "h:get_method('StartSaveAuto(System.Object, System.Int32, System.Boolean)'):call(nil, nil, %d, false)" % slot)
    lua("A", "ONLY20.log = {} return 1")
    r = on_update("A", "local h = sdk.find_type_definition('app.SaveLoadHelper') " + call + " return 'asked'")
    time.sleep(3)
    return lua("A", "return table.concat(ONLY20.log, ' | ')") if r == "asked" else "ERROR " + r


def stop_a():
    pid = sp.copy_pids().get("A")
    if pid:
        subprocess.run(["taskkill", "/PID", str(pid), "/F"], capture_output=True)
    for _ in range(30):
        if "A" not in sp.copy_pids():
            return
        time.sleep(1)


def pos():
    r = str(v8bots.lua("A", v8bots.PLAYER_LUA)[1]).split()
    return [float(x) for x in r[-3:]] if len(r) >= 4 else [0, 0, 0]


def near(a, b, m=6):
    return sum((x - y) ** 2 for x, y in zip(a, b)) ** .5 < m


def main(backup):
    d = folder()
    before = hashes(d)
    slot20 = [f for f in before if "020" in f]
    if slot20 or lua("A", STAMP) != "nil":
        raise SystemExit("slot 20 is used (or not readable): not run")
    if game_count() != len(sp.copy_pids()) or len(sp.copy_pids()) != 2:
        raise SystemExit("another Village is running, or not both copies: not run")
    if os.path.exists(backup):
        raise SystemExit("the backup folder is there already: not run")
    shutil.copytree(d, backup)
    if not check("every save copied", hashes(backup) == before, f"{len(before)} files"):
        raise SystemExit(1)
    keep = {f: (open(os.path.join(DATA, f), "rb").read() if os.path.exists(os.path.join(DATA, f)) else None) for f in MINE}
    new, moved = None, None
    try:
        # the guest in the host's world, with no co-op save yet
        for f in ("coop8_coopsaves.txt", "coop8_coopsaves_backup.txt", "coop8_coopsave_pending.txt"):
            open(os.path.join(DATA, f), "w").close()
        lua("A", "coop8_coopsave.list, coop8_coopsave.pending = {}, nil BOT_WALK.follow2 = false return 1")
        lua("B", "BOT_WALK.follow2 = false coop8_join_force('host') coop8_join_state.role = 'host' return 1")
        load_slot.main("A", "3")
        lua("A", "BOT_WALK.follow2 = false return 1")
        time.sleep(4)
        print("guard:", lua("A", snip("only20.lua")))
        lua("A", FAKE % "joined")
        lua("A", "coop8_join_state.role, coop8_join_state.phase = 'guest', nil return 1")
        time.sleep(2)
        lua("B", "coop8_join_state.role = 'host' return 1")
        s = info("A")["swaps"]
        print("asked:", lua("A", "return coop8_hostworld_load_now('Bot B')"))
        ok = into_play("A", swaps=s + 1)
        time.sleep(6)
        if not check("in the host's world, no co-op save", ok and lua("A", ST) == "true nil false", lua("A", ST)):
            return
        lua("A", INV + "INV(sdk.get_managed_singleton('app.InventoryManager')):call('setMoney', 8642) return 1")
        time.sleep(4)

        # the one-slot guard, shown to refuse while the normal one is still on
        lua("A", "ONLY20.open = true return 1")
        got = {n: ask_save(n) for n in ("auto", 3)}
        lua("A", "ONLY20.sys = pcall(function() local h = sdk.find_type_definition('app.SaveLoadHelper') for _, m in ipairs(h:get_methods()) do "
                 "if m:get_name() == 'StartSaveSystem' and m:get_num_params() == 1 then m:call(nil, nil) return end end end) ONLY20.log = {} return 1")
        time.sleep(3)
        got["system"] = lua("A", "return table.concat(ONLY20.log, ' | ')")
        print("  refused:", got)
        if not check("the one-slot guard refuses what reaches it", all("pass" not in v and "ERROR" not in v for v in got.values()) and "app.SaveDataGameSlot 0 refused" in got["auto"] and "app.SaveDataGameSlot 3 refused" in got[3], got):
            return
        if not check("  nothing written so far", hashes(d) == before):
            return

        # THE WRITE: the normal guard off for these seconds
        where, point = pos(), lua("A", POINT)
        nosave = os.path.join(DATA, "coop8_nosave.txt")
        open(nosave, "w").close()
        time.sleep(1.6)
        try:
            lua("A", "pcall(function() local m = sdk.get_managed_singleton('app.SaveLoadManager') m:call('SetPermissionSave', true) end) return 1")
            got = ask_save(20)
            time.sleep(6)
        finally:
            with open(nosave, "w") as f:
                f.write("bot run: saving blocked\n")
            lua("A", "ONLY20.open = false return 1")
        now = hashes(d)
        new = sorted(set(now) - set(before))
        check("slot 20 was written, by the game", got == "app.SaveDataGameSlot 20 pass" and len(new) == 1, f"{got} {new}")
        check("  every other save the same", all(now.get(f) == h for f, h in before.items()), [f for f, h in before.items() if now.get(f) != h])
        if len(new) != 1:
            return
        time.sleep(2)
        stamp, listed = lua("A", STAMP), lua("A", LISTED)
        check("  listed, with the game's own time stamp", stamp == listed and stamp.isdigit(), f"{stamp} {listed}")
        check("  the checkpoints go there now", lua("A", ST) == "true 20 false", lua("A", ST))
        check("  no note left", open(os.path.join(DATA, "coop8_coopsave_pending.txt")).read().strip() == "")
        time.sleep(12)
        kit = lua("A", "return fs.read('coop8_kit_slot20.txt') or 'none'")
        check("  its weapons and Lei on record", "8642" in kit, len(kit))
        print("  at", where, point)

        # after a restart of the game, alone
        stop_a()
        title_only.main("A")
        time.sleep(4)
        check("restarted: the same time stamp", lua("A", STAMP) == listed, f"{lua('A', STAMP)} {listed}")
        lua("A", FAKE % "none")
        time.sleep(1.5)
        line = lua("A", "local l = coop8_lobby_root_page().build()[1] return l.label .. ' ' .. tostring(l.value)")
        check("  the page offers it", line == "Continue co-op game Slot 20", line)
        lua("A", "coop8_lobby_root_page().build()[1].run() return 1")
        ok = into_play("A")
        time.sleep(6)
        check("Continue co-op game: there again", ok and lua("A", ST) == "true 20 true", lua("A", ST))
        check("  the same place", near(pos(), where), f"{pos()} {where}")
        check("  the same story step", lua("A", POINT) == point, f"{lua('A', POINT)} {point}")
        check("  the same Lei", lua("A", MONEY) == "8642", lua("A", MONEY))
        check("  the same weapons and Lei on record", lua("A", "return fs.read('coop8_kit_slot20.txt') or 'none'") == kit)
        # the game's own Continue: it picks (slot 0 on 2026-12-16, the system save being blocked); the state must fit what it loaded
        to_menu("A")
        lua("A", "return tostring(coop8_gamemenu_call('main', 'onContinueDecide'))")
        ok = into_play("A")
        time.sleep(6)
        slot = lua("A", "return tostring(sdk.get_managed_singleton('app.SaveLoadManager'):get_field('<slotIndex>k__BackingField'))")
        check("the game's own Continue: known for what it loaded", ok and lua("A", ST) == ("true 20 true" if slot == "20" else "false nil nil"), slot + ": " + lua("A", ST))
        # our own game after it
        load_slot.main("A", "3")
        time.sleep(6)
        check("our own slot 3 after it: our own game", lua("A", ST) == "false nil nil", lua("A", ST))

        # without the mod
        stop_a()
        moved = os.path.join(os.path.dirname(backup), "autorun_aside")
        os.makedirs(moved, exist_ok=True)
        real = sp.prepare

        def plain(only=None):
            real(only=only)
            for f in os.listdir(AUTORUN):
                if f.startswith("coop8_") and f not in ("coop8_dev.lua", "coop8_saveguard.lua"):
                    shutil.move(os.path.join(AUTORUN, f), os.path.join(moved, f))
        sp.prepare = plain
        try:
            title_only.main("A")
        finally:
            sp.prepare = real
        check("without the mod's scripts", lua("A", "return tostring(coop8_coopsave) .. tostring(coop8_kit)") == "nilnil")
        lua("A", "LOAD_TPS = nil LOAD_SLOT = 20 return 1")
        v8bots.lua("A", snip("load_nokeys.lua"), 20)
        end, t = time.time() + 240, ""
        while time.time() < end and "phase=done" not in t:
            time.sleep(2)
            t = open(os.path.join(DATA, "coop8_load.txt"), encoding="utf-8", errors="replace").read()
        time.sleep(5)
        check("  slot 20 loads as a plain save, at its place", "in the game" in t and near(pos(), where), f"{pos()} {where}")
        check("  its Lei", lua("A", MONEY) == "8642", lua("A", MONEY))
    finally:
        with open(os.path.join(DATA, "coop8_nosave.txt"), "w") as f:
            f.write("bot run: saving blocked\n")
        for f in set(os.listdir(d)) - set(before):          # (slot 20 was free when we began)
            if "020" in f:
                os.remove(os.path.join(d, f))
                print("deleted", f)
        time.sleep(3)
        stop_a()
        if moved:
            for f in os.listdir(moved):
                shutil.move(os.path.join(moved, f), os.path.join(AUTORUN, f))
        for f, b in keep.items():
            p = os.path.join(DATA, f)
            if b is not None:
                open(p, "wb").write(b)
            elif os.path.exists(p):
                os.remove(p)
        lua("B", "coop8_join_force(nil) return 1")
        after = hashes(d)
        check("the original saves, all the same", after == before, sorted(k for k in set(after) | set(before) if after.get(k) != before.get(k)))


if __name__ == "__main__":
    if len(sys.argv) != 3 or sys.argv[1] != "--owner-said-yes":
        raise SystemExit("needs the owner's yes for this run: see the top of this file")
    main(os.path.abspath(sys.argv[2]))
    sys.exit(done("TCR"))
