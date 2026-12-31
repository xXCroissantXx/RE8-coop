#!/usr/bin/env bash
# install-linux.sh: installs, updates or removes village-coop on Linux and SteamOS (Steam Deck), where Resident Evil
# Village runs through Proton. Run it from a terminal (Konsole in the Deck's Desktop Mode) in the extracted folder:
#
#     bash install-linux.sh             install or update (updating = running the new one over the old version)
#     bash install-linux.sh --uninstall remove
#
# What it does (the same as Install.cmd on Windows, plus two Proton steps):
#   1. Finds Resident Evil Village in your Steam libraries (normal, Flatpak and Snap Steam; SD cards too).
#   2. Takes REFramework (nightly-01480) from the bundled folder (a git checkout without it downloads it from
#      REFramework's official GitHub release) and checks each file's SHA-256. Only dinput8.dll from REFramework.zip
#      is used, plus the C# add-on (csharp-api.zip).
#   3. If the game's Proton prefix has no .NET 10 yet, gets the Windows .NET 10 runtime (bundled, or downloaded from
#      Microsoft) and checks its SHA-512. Every file is checked before anything changes.
#   4. Copies the mod's files into the game's reframework folder, removes scripts an older version had and this one
#      doesn't, and keeps your settings.
#   5. Puts .NET into the game's own Proton prefix (the mod's network part runs on it, inside Proton; nothing is
#      installed on your Linux system).
#   6. Shows the Steam launch option REFramework needs under Proton (you paste it into the game's Properties).
#
# Needs: bash, python3 (both part of SteamOS), and curl only when something has to be downloaded. No root/sudo.
# Options: --game-dir <folder with re8.exe>  --zip-dir <folder searched first for the REFramework / .NET files>
#          --friend-id <SteamID64, for F9 > Join a friend>  --no-dotnet  --uninstall
#          --yes (answer yes to the dinput8.dll question)

set -euo pipefail

RELEASE="https://github.com/praydog/REFramework-nightly/releases/download/nightly-01480-d8f215acbb7c69edfe959a8c60730f6910b12e52"
REF_ZIP_SHA="0256d8a31f9a8fc6b31ee295ce12a3f348288d316084dd3a2e9c32cee3de9155"
CS_ZIP_SHA="326f5801cf77f33ff59cc46a58514f08748a59f11c497e42634734b678558c48"
OUR_DINPUT="02fbd5fd044106e3bd95449d753f59682976c5173ee257f5a96314a9f9bf865b"   # dinput8.dll inside that REFramework.zip
OLD_DINPUTS="cb1acc11be71184be1eb5c29ccea2db156a55eee861686b71bbc522865d2c98a"   # and of earlier versions (v0.5.19 and older: nightly-01433), spaces between: updated without asking
# .NET runtime 10.0.15 (Windows x64), hash from Microsoft's release metadata (release-metadata/10.0/releases.json)
DOTNET_VER="10.0.15"
DOTNET_URL="https://builds.dotnet.microsoft.com/dotnet/Runtime/$DOTNET_VER/dotnet-runtime-$DOTNET_VER-win-x64.zip"
DOTNET_SHA512="06f0bedd59ae4ac722ada805a6d6bbf605bcdc790c71f59b7003878072902b5cde5dec8c40c0baa81192660d4748e9d79afdbdcb0c0ea9d6b821d0a044c4c6dd"
APPID=1196590
GAME_FOLDER="Resident Evil Village BIOHAZARD VILLAGE"
LAUNCH_OPTION='WINEDLLOVERRIDES="dinput8=n,b" %command%'

OUR_FILES=(
    "reframework/autorun/coop8_a_slots.lua"
    "reframework/autorun/coop8_ghost.lua"
    "reframework/autorun/coop8_story.lua"
    "reframework/autorun/coop8_check.lua"
    "reframework/autorun/coop8_enemies.lua"
    "reframework/autorun/coop8_world.lua"
    "reframework/autorun/coop8_gimmicks.lua"
    "reframework/autorun/coop8_revive.lua"
    "reframework/autorun/coop8_menu.lua"
    "reframework/autorun/coop8_weapons.lua"
    "reframework/autorun/coop8_hostworld.lua"
    "reframework/autorun/coop8_coopsave.lua"
    "reframework/autorun/coop8_items.lua"
    "reframework/autorun/coop8_goals.lua"
    "reframework/autorun/coop8_carry.lua"
    "reframework/autorun/coop8_mech.lua"
    "reframework/autorun/coop8_cores.lua"
    "reframework/autorun/coop8_areas.lua"
    "reframework/autorun/coop8_press.lua"
    "reframework/autorun/coop8_tough.lua"
    "reframework/autorun/coop8_hide.lua"
    "reframework/autorun/coop8_results.lua"
    "reframework/autorun/coop8_vote.lua"
    "reframework/autorun/coop8_badges.lua"
    "reframework/autorun/coop8_split.lua"
    "reframework/autorun/coop8_join.lua"
    "reframework/autorun/coop8_gamemenu.lua"
    "reframework/autorun/coop8_lobby.lua"
    "reframework/autorun/coop8_lobbyui.lua"
    "reframework/autorun/coop8_lobbyscene.lua"
    "reframework/autorun/coop8_rose.lua"
    "reframework/autorun/coop8_mercs.lua"
    "reframework/autorun/coop8_lift.lua"
    "reframework/autorun/coop8_rocket.lua"
    "reframework/autorun/coop8_blast.lua"
    "reframework/autorun/coop8_pausemenu.lua"
    "reframework/autorun/coop8_stage.lua"
    "reframework/data/coop8/view_fps.png"
    "reframework/data/coop8/view_tps.png"
    "reframework/autorun/coop8_kit.lua"
    "reframework/autorun/coop8_marker.lua"
    "reframework/autorun/coop8_pace.lua"
    "reframework/plugins/source/CoopNet.cs"
)
# Research and test tools from development builds; never part of a release.
DEV_FILES=("reframework/autorun/coop8_dev.lua" "reframework/autorun/coop8_probe.lua" "reframework/autorun/coop8_saveguard.lua"
           "reframework/autorun/coop8_flowtrace.lua" "reframework/data/coop8_run.lua")
VERSION_REL="reframework/data/village-coop-version.txt"

GAME_DIR="" ZIP_DIR="" FRIEND_ID="" UNINSTALL=0 NO_DOTNET=0 YES=0
while [ $# -gt 0 ]; do
    case "$1" in
        --game-dir) GAME_DIR="$2"; shift 2 ;;
        --zip-dir) ZIP_DIR="$2"; shift 2 ;;
        --friend-id) FRIEND_ID="$2"; shift 2 ;;
        --uninstall) UNINSTALL=1; shift ;;
        --no-dotnet) NO_DOTNET=1; shift ;;
        --yes) YES=1; shift ;;
        -h|--help) sed -n '2,24p' "$0"; exit 0 ;;
        *) echo "Unknown option: $1"; exit 1 ;;
    esac
done

if [ -t 1 ]; then Y=$'\e[33m' R=$'\e[31m' N=$'\e[0m'; else Y="" R="" N=""; fi
say() { printf '%s\n' "$*"; }
warn() { printf '%s%s%s\n' "$Y" "$*" "$N"; }
fail() { printf '%s%s%s\n' "$R" "$*" "$N"; exit 1; }

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
mod_version() {   # mod_version <coop8_menu.lua>: its VERSION line's value, or nothing
    [ -f "$1" ] || return 0
    sed -n 's/^local VERSION = "\([0-9][0-9.]*\)".*/\1/p' "$1" | head -n 1
}
NEW_VERSION="$(mod_version "$HERE/reframework/autorun/coop8_menu.lua")"
if [ "$UNINSTALL" = 0 ]; then   # the whole package next to the script: nothing left out of the extraction
    missing=""
    for f in "${OUR_FILES[@]}" "reframework/data/coopnet_config.json"; do
        if [ ! -f "$HERE/$f" ]; then missing="$f"; break; fi
    done
    if [ -z "$NEW_VERSION" ] || [ -n "$missing" ]; then
        fail "The installer's files aren't all next to it${missing:+ ($missing is missing)}. Extract the whole archive first (right-click it > Extract > Extract archive here), then run bash install-linux.sh in the folder it makes."
    fi
    if [ -d "$HERE/bundled" ]; then
        for b in REFramework.zip csharp-api.zip; do
            [ -f "$HERE/bundled/$b" ] || fail "bundled/$b is missing: the archive wasn't extracted completely. Nothing was changed. Extract the whole archive again, then run bash install-linux.sh."
        done
    fi
fi
if [ -n "$FRIEND_ID" ] && ! [[ "$FRIEND_ID" =~ ^7656119[0-9]{10}$ ]]; then
    fail "--friend-id: that doesn't look like a SteamID64 (17 digits starting with 7656119). Nothing was changed."
fi
PY=""
for c in python3 python; do
    if command -v "$c" >/dev/null 2>&1 && "$c" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 6) else 1)' >/dev/null 2>&1; then PY="$c"; break; fi
done
[ -n "$PY" ] || fail "python3 was not found (it comes with SteamOS and nearly every Linux). Install python3 and run this again."

# One small Python helper for the parts bash is bad at (zip, hashes, Steam's library list, JSON).
helper() { "$PY" -I - "$@" <<'PYEOF'
import hashlib, json, os, re, sys, zipfile
cmd, a = sys.argv[1], sys.argv[2:]
try: sys.stdout.reconfigure(newline=chr(10))
except Exception: pass
if cmd == "hash":                      # hash <algo> <file>
    h = hashlib.new(a[0])
    with open(a[1], "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""): h.update(b)
    print(h.hexdigest())
elif cmd == "libraries":               # libraries <steam root>...: every library folder, one per line
    seen = []
    for root in a:
        if not os.path.isdir(root): continue
        seen.append(root)
        for vdf in ("steamapps/libraryfolders.vdf", "config/libraryfolders.vdf"):
            p = os.path.join(root, vdf)
            if os.path.isfile(p):
                for m in re.finditer(r'"path"\s+"([^"]+)"', open(p, encoding="utf-8", errors="replace").read()):
                    seen.append(m.group(1).replace("\\\\", "\\"))
    out = []
    for s in seen:
        s = os.path.realpath(s)
        if s not in out: out.append(s)
    print("\n".join(out))
elif cmd == "extract-one":             # extract-one <zip> <member> <dest file>
    with zipfile.ZipFile(a[0]) as z, z.open(a[1]) as src, open(a[2] + ".tmp", "wb") as dst:
        dst.write(src.read())
    os.replace(a[2] + ".tmp", a[2])
elif cmd == "extract-all":             # extract-all <zip> <dest dir>
    dest = os.path.realpath(a[1])
    with zipfile.ZipFile(a[0]) as z:
        for m in z.infolist():
            target = os.path.realpath(os.path.join(dest, m.filename))
            if not target.startswith(dest + os.sep) and target != dest:
                sys.exit("unsafe path in zip: " + m.filename)
        z.extractall(dest)
elif cmd == "net-ok":                  # net-ok <dotnet dir>: "yes" if a whole .NET 10 runtime is there, else "no"
    # whole: hostfxr.dll, and a shared/Microsoft.NETCore.App/10.x folder with every file its deps.json names (an
    # extraction cut short left a folder that used to count as installed for good; audit 2026-12-18)
    dn, ok = a[0], False
    fxr = os.path.join(dn, "host", "fxr")
    rt = os.path.join(dn, "shared", "Microsoft.NETCore.App")
    if os.path.isdir(fxr) and any(os.path.isfile(os.path.join(fxr, v, "hostfxr.dll")) for v in os.listdir(fxr)) \
            and os.path.isdir(rt):
        for v in (n for n in os.listdir(rt) if n.startswith("10.")):
            try:
                with open(os.path.join(rt, v, "Microsoft.NETCore.App.deps.json"), encoding="utf-8-sig") as f:
                    deps = json.load(f)
            except Exception:
                continue
            names = {k.split("/")[-1] for t in deps.get("targets", {}).values() for lib in t.values()
                     for kind in ("runtime", "native") for k in lib.get(kind, {})}
            if names and all(os.path.isfile(os.path.join(rt, v, n)) for n in names):
                ok = True
                break
    print("yes" if ok else "no")
elif cmd == "extract-net":             # extract-net <zip> <dotnet dir>: every file put in place whole, deps.json last
    import shutil
    dest = os.path.realpath(a[1])
    tmp = os.path.join(dest, ".village-coop-net")
    if os.path.isdir(tmp): shutil.rmtree(tmp)
    os.makedirs(tmp)
    with zipfile.ZipFile(a[0]) as z:
        for m in z.infolist():
            target = os.path.realpath(os.path.join(tmp, m.filename))
            if not target.startswith(os.path.realpath(tmp) + os.sep):
                sys.exit("unsafe path in zip: " + m.filename)
        z.extractall(tmp)
    files = []
    for root, _, names in os.walk(tmp):
        for n in names: files.append(os.path.relpath(os.path.join(root, n), tmp))
    files.sort(key=lambda f: f.endswith(".deps.json"))
    for f in files:
        out = os.path.join(dest, f)
        os.makedirs(os.path.dirname(out), exist_ok=True)
        os.replace(os.path.join(tmp, f), out)
    shutil.rmtree(tmp)
elif cmd == "config":                  # config <cfg path> <default cfg path> <friend id or "">: prints "kept|saved <peer id>"
    cfg, kept = None, False
    try:
        with open(a[0], encoding="utf-8-sig") as f: cfg = json.load(f)
    except Exception: cfg = None
    if isinstance(cfg, dict): kept = True
    else:
        with open(a[1], encoding="utf-8-sig") as f: cfg = json.load(f)
    if a[2]: cfg["peerSteamId"] = a[2]
    cfg["mode"] = "steam"
    os.makedirs(os.path.dirname(a[0]), exist_ok=True)
    with open(a[0], "w", encoding="utf-8", newline="\n") as f: json.dump(cfg, f, indent=2)
    print(("kept " if kept else "saved ") + str(cfg.get("peerSteamId", "")))
PYEOF
}

find_game() {
    local roots=(
        "${STEAM_ROOT:-}"
        "$HOME/.local/share/Steam"
        "$HOME/.steam/steam"
        "$HOME/.steam/root"
        "$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam"
        "$HOME/snap/steam/common/.local/share/Steam"
    )
    local lib
    while IFS= read -r lib; do
        lib="${lib%$'\r'}"
        [ -n "$lib" ] || continue
        if [ -f "$lib/steamapps/common/$GAME_FOLDER/re8.exe" ]; then
            printf '%s\n' "$lib/steamapps/common/$GAME_FOLDER"; return 0
        fi
    done < <(helper libraries "${roots[@]}")
    return 1
}

if [ -z "$GAME_DIR" ]; then GAME_DIR="$(find_game || true)"; fi
if [ -z "$GAME_DIR" ] || [ ! -f "$GAME_DIR/re8.exe" ]; then
    fail "Resident Evil Village (Steam) was not found. Is it installed through Steam? (You can also run: bash install-linux.sh --game-dir \"<folder with re8.exe>\")"
fi
GAME_DIR="$(cd "$GAME_DIR" && pwd)"
say "Resident Evil Village found: $GAME_DIR"
if command -v pgrep >/dev/null && pgrep -f 're8\.exe' >/dev/null 2>&1; then
    fail "Resident Evil Village is running. Close the game and run this again."
fi
# The game's Proton prefix sits in the same Steam library: <library>/steamapps/compatdata/1196590/pfx
LIB_STEAMAPPS="$(cd "$GAME_DIR/../.." && pwd)"
PFX="$LIB_STEAMAPPS/compatdata/$APPID/pfx"
DN="$PFX/drive_c/Program Files/dotnet"
AUTORUN="$GAME_DIR/reframework/autorun"
VERSION_FILE="$GAME_DIR/$VERSION_REL"

remove_old_scripts() {   # coop8_*.lua this version doesn't have: left by older versions
    local f name keep o
    for f in "$AUTORUN"/coop8_*.lua; do
        [ -f "$f" ] || continue
        name="${f##*/}" keep=0
        for o in "${OUR_FILES[@]}"; do [ "${o##*/}" = "$name" ] && keep=1; done
        if [ "$keep" = 0 ]; then rm -f "$f"; say "Removed old reframework/autorun/$name"; fi
    done
}

if [ "$UNINSTALL" = 1 ]; then
    d="$GAME_DIR/dinput8.dll"
    if [ -f "$d" ]; then
        case " $OUR_DINPUT $OLD_DINPUTS " in
            *" $(helper hash sha256 "$d") "*) rm -f "$d"; say "Removed REFramework's dinput8.dll." ;;
            *) warn "dinput8.dll is not the one this installer puts there (another mod?): left alone." ;;
        esac
    fi
    for f in "${OUR_FILES[@]}" "${DEV_FILES[@]}" "$VERSION_REL"; do
        if [ -f "$GAME_DIR/$f" ]; then rm -f "$GAME_DIR/$f"; say "Removed $f"; fi
    done
    remove_old_scripts
    baks=""
    for b in "$GAME_DIR"/dinput8.dll.backup*; do [ -f "$b" ] && baks="$baks${baks:+, }${b##*/}"; done
    if [ -n "$baks" ]; then say "Kept from before: $baks (the dinput8.dll files this installer replaced). Rename one to dinput8.dll to use it again."; fi
    say "village-coop is off. Your settings and the reframework folder are left in place (it does nothing without dinput8.dll); delete it if you like."
    say "You can also take the launch option out of the game's Properties in Steam (it does nothing on its own)."
    if [ -d "$DN" ]; then
        say "The .NET runtime in the game's Proton prefix is left in place (only this game sees it): $DN"
    fi
    exit 0
fi

# Installing, updating or reinstalling?
OLD_VERSION=""
if [ -f "$VERSION_FILE" ]; then
    v="$(tr -d ' \r\n' < "$VERSION_FILE")"
    if [[ "$v" =~ ^[0-9][0-9.]*$ ]]; then OLD_VERSION="$v"; fi
fi
[ -n "$OLD_VERSION" ] || OLD_VERSION="$(mod_version "$AUTORUN/coop8_menu.lua")"
if [ -n "$OLD_VERSION" ] && [ "$OLD_VERSION" = "$NEW_VERSION" ]; then say "Reinstalling village-coop v$NEW_VERSION"
elif [ -n "$OLD_VERSION" ]; then say "Updating village-coop v$OLD_VERSION -> v$NEW_VERSION"
elif compgen -G "$AUTORUN/coop8_*.lua" >/dev/null; then say "Updating village-coop (older version) -> v$NEW_VERSION"
else say "Installing village-coop v$NEW_VERSION"; fi

TMP="$(mktemp -d "${TMPDIR:-/tmp}/village-coop.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

fetch() {   # fetch <name> <url> <algo> <hash>: --zip-dir first, then bundled/, then the official download
    local dst="$TMP/$1" src="" d h
    for d in "$ZIP_DIR" "$HERE/bundled"; do
        if [ -n "$d" ] && [ -f "$d/$1" ]; then src="$d/$1"; break; fi
    done
    if [ -n "$src" ]; then cp "$src" "$dst"
    else
        command -v curl >/dev/null || fail "curl was not found, and $1 has to be downloaded. Install curl and run this again."
        say "Downloading $1 ..."
        curl -fL --retry 3 --proto '=https' --tlsv1.2 -o "$dst" "$2" || fail "Downloading $1 failed (internet connection?). Nothing was changed; run this again. (Or download it yourself from $2 into the bundled folder next to install-linux.sh, then run this again.)"
    fi
    h="$(helper hash "$3" "$dst")"
    if [ "$h" != "$4" ]; then
        rm -f "$dst"
        if [ -n "$src" ]; then fail "$src is damaged (its ${3^^} doesn't match the published one). Nothing was changed: download village-coop again, extract it, and run this again."; fi
        fail "$1 was damaged on the way (its ${3^^} doesn't match the published one). Nothing was changed: run this again."
    fi
    say "  $1: ${3^^} OK"
}

# 1. Every file checked before anything changes
fetch REFramework.zip "$RELEASE/REFramework.zip" sha256 "$REF_ZIP_SHA"
fetch csharp-api.zip "$RELEASE/csharp-api.zip" sha256 "$CS_ZIP_SHA"
DOTNET="needed"
if [ "$NO_DOTNET" = 1 ]; then DOTNET="skipped"; say "Skipping .NET (--no-dotnet)."
elif [ ! -d "$PFX/drive_c" ]; then DOTNET="no-prefix"
elif [ "$(helper net-ok "$DN")" = yes ]; then DOTNET="found"; say ".NET 10 runtime: already in the game's Proton prefix."
else
    if ls -d "$DN/shared/Microsoft.NETCore.App/10."* >/dev/null 2>&1; then say "The .NET 10 runtime in the game's Proton prefix is incomplete: it will be put in again."; fi
    fetch "dotnet-runtime-$DOTNET_VER-win-x64.zip" "$DOTNET_URL" sha512 "$DOTNET_SHA512"; fi

# 2. REFramework: ours, or ask before replacing someone else's dinput8.dll (kept as a backup)
D="$GAME_DIR/dinput8.dll"
REPLACE=1
if [ -f "$D" ]; then
    cur="$(helper hash sha256 "$D")"
    if [ "$cur" = "$OUR_DINPUT" ]; then REPLACE=0; say "REFramework (the tested version) is already installed."
    elif [[ " $OLD_DINPUTS " == *" $cur "* ]]; then say "Updating REFramework (an earlier village-coop's version is installed)."
    else
        # (an earlier backup is never overwritten: the next free name, dinput8.dll.backup2, 3...)
        bak="$D.backup" n=2
        while [ -e "$bak" ]; do bak="$D.backup$n" n=$((n + 1)); done
        warn "A different dinput8.dll is already in the game folder (another REFramework version or another mod)."
        if [ "$YES" = 1 ]; then a=y; else read -r -p "Replace it with the tested REFramework? The old one is kept as ${bak##*/} (y/n) " a || a=""; fi
        case "$a" in [yY]*) cp "$D" "$bak"; say "The old dinput8.dll is kept as ${bak##*/}." ;; *) fail "Stopped: nothing was changed." ;; esac
    fi
fi
if [ "$REPLACE" = 1 ]; then helper extract-one "$TMP/REFramework.zip" dinput8.dll "$D"; say "REFramework installed (dinput8.dll)."; fi
helper extract-all "$TMP/csharp-api.zip" "$GAME_DIR"
say "REFramework C# add-on installed."
# The add-on's console window stays hidden unless the player has switched it on (REFramework menu (Insert) >
# REFramework.NET > Show Console Window saves this file): it isn't needed to play, and closing it closes the game.
NET_SETTINGS="$GAME_DIR/reframework/plugins/REFramework.NET.settings.json"
if [ ! -f "$NET_SETTINGS" ]; then
    mkdir -p "$(dirname "$NET_SETTINGS")"
    printf '%s' '{"ShowConsole":false}' > "$NET_SETTINGS"
    say "Its console window is set to stay hidden (Insert > REFramework.NET > Show Console Window shows it)."
fi

# 3. The mod's files; older versions' leftovers and development tools go
for f in "${OUR_FILES[@]}"; do
    mkdir -p "$(dirname "$GAME_DIR/$f")"
    cp -f "$HERE/$f" "$GAME_DIR/$f"
done
for f in "${DEV_FILES[@]}"; do
    if [ -f "$GAME_DIR/$f" ]; then rm -f "$GAME_DIR/$f"; say "Removed development tool $f"; fi
done
remove_old_scripts
say "village-coop files installed."

# 4. Settings: kept as they are (Steam mode); the default ones only when there are none yet. No SteamID question:
#    sessions need none (--friend-id sets one for F9 > Join a friend).
CFG="$GAME_DIR/reframework/data/coopnet_config.json"
res="$(helper config "$CFG" "$HERE/reframework/data/coopnet_config.json" "$FRIEND_ID")"
how="${res%% *}" peer="${res#* }"
if [ -n "$peer" ]; then say "Co-op settings $how: Steam mode, friend $peer (F9 > Join a friend)."
else say "Co-op settings $how: Steam mode, no friend's SteamID set (sessions need none)."; fi
printf '%s' "$NEW_VERSION" > "$VERSION_FILE"

# 5. .NET 10 inside the game's Proton prefix
if [ "$DOTNET" = "needed" ]; then
    mkdir -p "$DN"
    helper extract-net "$TMP/dotnet-runtime-$DOTNET_VER-win-x64.zip" "$DN"
    say ".NET $DOTNET_VER runtime put in the game's Proton prefix (Microsoft's software, under Microsoft's .NET Library License)."
elif [ "$DOTNET" = "no-prefix" ]; then
    warn "The game's Proton prefix doesn't exist yet ($PFX)."
    warn "Start Resident Evil Village once from Steam, quit it at the title screen, then run this again to add .NET."
fi

# 6. Launch option
say ""
say "ONE STEP LEFT, the first time only, in Steam: right-click Resident Evil Village > Properties > General > Launch Options, and paste:"
say ""
say "    $LAUNCH_OPTION"
say ""
if command -v wl-copy >/dev/null 2>&1 && printf '%s' "$LAUNCH_OPTION" | wl-copy 2>/dev/null; then say "(It's already copied: just paste it.)"
elif command -v xclip >/dev/null 2>&1 && printf '%s' "$LAUNCH_OPTION" | xclip -selection clipboard 2>/dev/null; then say "(It's already copied: just paste it.)"
fi
say "Without it Proton ignores REFramework and the game starts without the mod."
say "If the mod doesn't start, pick Proton Experimental in Properties > Compatibility and try again."
say ""
say "Done: village-coop v$NEW_VERSION. Start the game from Steam and load into the game (first or third person)."
say "The first start takes a few minutes longer while REFramework sets itself up."
say "In the main menu, pick Co-op to host or join a session; in the game, F9 (or both sticks in, L3 + R3) opens the co-op menu."
[ "$DOTNET" != "no-prefix" ] || warn "Remember: run this again after the game's first start so the network part gets .NET."
