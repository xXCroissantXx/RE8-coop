"""split_steamlist.py (dev test, part of split_real.py's save test): files copied into remote/win64_save_split1 or 2 are given to
Steam (ISteamRemoteStorage.FileWrite, the same bytes), or the game doesn't see them: it lists what Steam knows, not the disk.
Only names in those two folders are ever written. No game may run.     python -I split_steamlist.py [list]"""
import ctypes as C, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import start_pair as sp, v8bots  # noqa: E402

OK_NAME = re.compile(r"win64_save_split[12]/data\d{2,3}(-1|Slot)?\.bin\Z")
if sp.copy_pids():
    raise SystemExit("a copy is running: not run")
os.environ["SteamAppId"] = os.environ["SteamGameId"] = "1196590"
d = C.CDLL(os.path.join(sp.COPIES["B"]["dir"], "steam_api64.dll"))
d.SteamAPI_Init.restype = C.c_bool
if not d.SteamAPI_Init():
    raise SystemExit("Steam didn't answer")
try:
    f = d.SteamInternal_FindOrCreateUserInterface; f.restype = C.c_void_p; f.argtypes = [C.c_int, C.c_char_p]
    ver = b"STEAMREMOTESTORAGE_INTERFACE_VERSION014"        # (the one re8.exe asks for)
    rs = f(d.SteamAPI_GetHSteamUser(), ver)
    if not rs:
        raise SystemExit("no remote storage")
    cnt, name, wr = d.SteamAPI_ISteamRemoteStorage_GetFileCount, d.SteamAPI_ISteamRemoteStorage_GetFileNameAndSize, d.SteamAPI_ISteamRemoteStorage_FileWrite
    cnt.argtypes = [C.c_void_p]; cnt.restype = C.c_int32
    name.argtypes = [C.c_void_p, C.c_int, C.POINTER(C.c_int32)]; name.restype = C.c_char_p
    wr.argtypes = [C.c_void_p, C.c_char_p, C.c_char_p, C.c_int32]; wr.restype = C.c_bool

    def listed():
        n = C.c_int32(); return {name(rs, i, C.byref(n)).decode(): n.value for i in range(cnt(rs))}
    have = listed(); print("listed before:", len(have), sorted(k for k in have if "split" in k))
    if "list" not in sys.argv:
        root = next(p for p in (os.path.join(v8bots.STEAM_USERDATA, a, "1196590", "remote") for a in os.listdir(v8bots.STEAM_USERDATA)) if os.path.isdir(p))
        for sub in ("win64_save_split1", "win64_save_split2"):
            for fn in sorted(os.listdir(os.path.join(root, sub))):
                key = f"{sub}/{fn}"
                if not OK_NAME.match(key):
                    print("skipped", key); continue
                b = open(os.path.join(root, sub, fn), "rb").read()
                if have.get(key) != len(b):
                    print(key, len(b), "ok" if wr(rs, key.encode(), b, len(b)) else "REFUSED")
        have = listed(); print("listed after:", len(have))
finally:
    d.SteamAPI_Shutdown()
