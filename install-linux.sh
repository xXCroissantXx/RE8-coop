#!/usr/bin/env bash
# install-linux.sh: installs (or removes) village-coop on Linux and SteamOS (Steam Deck), where Resident Evil
# Village runs through Proton. Run it from a terminal (Konsole in the Deck's Desktop Mode):
#
#     bash install-linux.sh             install or update
#     bash install-linux.sh --uninstall remove
#
# What it does (the same as Install.cmd on Windows, plus two Proton steps):
#   1. Finds Resident Evil Village in your Steam libraries (normal, Flatpak and Snap Steam; SD cards too).
#   2. Downloads REFramework (nightly-01433) from its official GitHub release and checks each file's SHA-256.
#      Only dinput8.dll from REFramework.zip is used, plus the C# add-on (csharp-api.zip).
#   3. Puts the Windows .NET 10 runtime into the game's own Proton prefix (downloaded from Microsoft, SHA-512
#      checked). The mod's network part runs on it, inside Proton. Nothing is installed on your Linux system.
#   4. Copies the mod's files into the game's reframework folder.
#   5. Asks for your friend's SteamID64 and writes reframework/data/coopnet_config.json.
#   6. Shows the Steam launch option REFramework needs under Proton (you paste it into the game's Properties).
#
# Needs: bash, curl, python3 (all part of SteamOS). No root/sudo.
# Options (for testing): --game-dir <folder> --zip-dir <folder with the zips> --friend-id <id> --no-dotnet
#                        --uninstall --yes (answer yes to the dinput8.dll question)

set -euo pipefail

RELEASE="https://github.com/praydog/REFramework-nightly/releases/download/nightly-01433-d4611aef1d63effd3a736bdf9404ea702428017d"
REF_ZIP_SHA="b3ff4f497be6f108ef494c2c02156b61b8d04f3171378ecc0dc28c218ee296b3"
CS_ZIP_SHA="87a909fedbec028ccd7017cc1dfb671d9f4206f07520bcb114fc6ecd74e8629b"
OUR_DINPUT="cb1acc11be71184be1eb5c29ccea2db156a55eee861686b71bbc522865d2c98a"   # dinput8.dll inside that REFramework.zip
# .NET runtime 10.0.15 (Windows x64), hash from Microsoft's release metadata (release-metadata/10.0/releases.json)
DOTNET_VER="10.0.15"
DOTNET_URL="https://builds.dotnet.microsoft.com/dotnet/Runtime/$DOTNET_VER/dotnet-runtime-$DOTNET_VER-win-x64.zip"
DOTNET_SHA512="06f0bedd59ae4ac722ada805a6d6bbf605bcdc790c71f59b7003878072902b5cde5dec8c40c0baa81192660d4748e9d79afdbdcb0c0ea9d6b821d0a044c4c6dd"
APPID=1196590
GAME_FOLDER="Resident Evil Village BIOHAZARD VILLAGE"
LAUNCH_OPTION='WINEDLLOVERRIDES="dinput8=n,b" %command%'

OUR_FILES=(
    "reframework/autorun/coop8_ghost.lua"
    "reframework/autorun/coop8_story.lua"
    "reframework/autorun/coop8_enemies.lua"
    "reframework/autorun/coop8_world.lua"
    "reframework/autorun/coop8_gimmicks.lua"
    "reframework/autorun/coop8_revive.lua"
    "reframework/autorun/coop8_menu.lua"
    "reframework/autorun/coop8_weapons.lua"
    "reframework/autorun/coop8_items.lua"
    "reframework/autorun/coop8_goals.lua"
    "reframework/autorun/coop8_carry.lua"
    "reframework/autorun/coop8_join.lua"
    "reframework/autorun/coop8_gamemenu.lua"
    "reframework/autorun/coop8_lobby.lua"
    "reframework/plugins/source/CoopNet.cs"
)
# Research and test tools from development builds; never part of a release.
DEV_FILES=("reframework/autorun/coop8_dev.lua" "reframework/autorun/coop8_probe.lua" "reframework/autorun/coop8_saveguard.lua"
           "reframework/autorun/coop8_flowtrace.lua" "reframework/data/coop8_run.lua")

GAME_DIR="" ZIP_DIR="" FRIEND_ID="" UNINSTALL=0 NO_DOTNET=0 YES=0
while [ $# -gt 0 ]; do
    case "$1" in
        --game-dir) GAME_DIR="$2"; shift 2 ;;
        --zip-dir) ZIP_DIR="$2"; shift 2 ;;
        --friend-id) FRIEND_ID="$2"; shift 2 ;;
        --uninstall) UNINSTALL=1; shift ;;
        --no-dotnet) NO_DOTNET=1; shift ;;
        --yes) YES=1; shift ;;
        -h|--help) sed -n '2,20p' "$0"; exit 0 ;;
        *) echo "Unknown option: $1"; exit 1 ;;
    esac
done

if [ -t 1 ]; then Y=$'\e[33m' R=$'\e[31m' N=$'\e[0m'; else Y="" R="" N=""; fi
say() { printf '%s\n' "$*"; }
warn() { printf '%s%s%s\n' "$Y" "$*" "$N"; }
fail() { printf '%s%s%s\n' "$R" "$*" "$N"; exit 1; }

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PY=""
for c in python3 python; do
    if command -v "$c" >/dev/null 2>&1 && "$c" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 6) else 1)' >/dev/null 2>&1; then PY="$c"; break; fi
done
[ -n "$PY" ] || fail "python3 was not found (it comes with SteamOS and nearly every Linux). Install python3 and run this again."
command -v curl >/dev/null || [ -n "$ZIP_DIR" ] || fail "curl was not found. Install curl and run this again."

# One small Python helper for the parts bash is bad at (zip, hashes, Steam's library list, JSON).
helper() { "$PY" - "$@" <<'PYEOF'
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
elif cmd == "config":                  # config <cfg path> <default cfg path> <friend id or "">: prints the peer id
    cfg = None
    try:
        with open(a[0], encoding="utf-8-sig") as f: cfg = json.load(f)
    except Exception: cfg = None
    if not isinstance(cfg, dict):
        with open(a[1], encoding="utf-8-sig") as f: cfg = json.load(f)
    if a[2]: cfg["peerSteamId"] = a[2]
    cfg["mode"] = "steam"
    os.makedirs(os.path.dirname(a[0]), exist_ok=True)
    with open(a[0], "w", encoding="utf-8", newline="\n") as f: json.dump(cfg, f, indent=2)
    print(cfg.get("peerSteamId", ""))
elif cmd == "peer":                    # peer <cfg path>: the friend id already saved, or ""
    try:
        with open(a[0], encoding="utf-8-sig") as f: print(json.load(f).get("peerSteamId", ""))
    except Exception: print("")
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

if [ "$UNINSTALL" = 1 ]; then
    d="$GAME_DIR/dinput8.dll"
    if [ -f "$d" ]; then
        if [ "$(helper hash sha256 "$d")" = "$OUR_DINPUT" ]; then rm -f "$d"; say "Removed REFramework's dinput8.dll."
        else warn "dinput8.dll is not the one this installer puts there (another mod?): left alone."; fi
    fi
    for f in "${OUR_FILES[@]}" "${DEV_FILES[@]}"; do
        if [ -f "$GAME_DIR/$f" ]; then rm -f "$GAME_DIR/$f"; say "Removed $f"; fi
    done
    say "village-coop is off. The reframework folder is left in place (it does nothing without dinput8.dll); delete it if you like."
    say "You can also take the launch option out of the game's Properties in Steam (it does nothing on its own)."
    if [ -d "$PFX/drive_c/Program Files/dotnet" ]; then
        say "The .NET runtime in the game's Proton prefix is left in place (only this game sees it): $PFX/drive_c/Program Files/dotnet"
    fi
    exit 0
fi

TMP="$(mktemp -d "${TMPDIR:-/tmp}/village-coop.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

fetch() {   # fetch <name> <url> <algo> <hash>
    local dst="$TMP/$1"
    if [ -n "$ZIP_DIR" ] && [ -f "$ZIP_DIR/$1" ]; then cp "$ZIP_DIR/$1" "$dst"
    else
        say "Downloading $1 ..."
        curl -fL --retry 3 --proto '=https' --tlsv1.2 -o "$dst" "$2" || fail "Download of $1 failed (internet connection?). Stopped here; run this again."
    fi
    local h; h="$(helper hash "$3" "$dst")"
    [ "$h" = "$4" ] || fail "$1: $3 mismatch (got $h). Stopped here: that file was not used."
    say "  $1: ${3^^} OK"
}

# 1. REFramework
fetch REFramework.zip "$RELEASE/REFramework.zip" sha256 "$REF_ZIP_SHA"
fetch csharp-api.zip "$RELEASE/csharp-api.zip" sha256 "$CS_ZIP_SHA"
D="$GAME_DIR/dinput8.dll"
REPLACE=1
if [ -f "$D" ]; then
    if [ "$(helper hash sha256 "$D")" = "$OUR_DINPUT" ]; then REPLACE=0; say "REFramework (the tested version) is already installed."
    else
        warn "A different dinput8.dll is already in the game folder (another REFramework version or another mod)."
        if [ "$YES" = 1 ]; then a=y; else read -r -p "Replace it with the tested REFramework? The old one is kept as dinput8.dll.backup (y/n) " a; fi
        case "$a" in [yY]*) cp -f "$D" "$D.backup" ;; *) fail "Stopped: nothing was changed." ;; esac
    fi
fi
if [ "$REPLACE" = 1 ]; then helper extract-one "$TMP/REFramework.zip" dinput8.dll "$D"; say "REFramework installed (dinput8.dll)."; fi
helper extract-all "$TMP/csharp-api.zip" "$GAME_DIR"
say "REFramework C# add-on installed."

# 2. .NET 10 inside the game's Proton prefix
DOTNET_OK=1
if [ "$NO_DOTNET" = 1 ]; then say "Skipping .NET (--no-dotnet)."
elif [ ! -d "$PFX/drive_c" ]; then
    DOTNET_OK=0
    warn "The game's Proton prefix doesn't exist yet ($PFX)."
    warn "Start Resident Evil Village once from Steam, quit it at the title screen, then run this again to add .NET."
else
    DN="$PFX/drive_c/Program Files/dotnet"
    if ls -d "$DN/shared/Microsoft.NETCore.App/10."* >/dev/null 2>&1; then
        say ".NET 10 runtime: already in the game's Proton prefix."
    else
        fetch "dotnet-runtime-$DOTNET_VER-win-x64.zip" "$DOTNET_URL" sha512 "$DOTNET_SHA512"
        mkdir -p "$DN"
        helper extract-all "$TMP/dotnet-runtime-$DOTNET_VER-win-x64.zip" "$DN"
        say ".NET $DOTNET_VER runtime put in the game's Proton prefix."
    fi
fi

# 3. The mod's files
for f in "${OUR_FILES[@]}"; do
    mkdir -p "$(dirname "$GAME_DIR/$f")"
    cp -f "$HERE/$f" "$GAME_DIR/$f"
done
for f in "${DEV_FILES[@]}"; do
    if [ -f "$GAME_DIR/$f" ]; then rm -f "$GAME_DIR/$f"; say "Removed development tool $f"; fi
done
say "village-coop files installed."

# 4. Friend's SteamID64
CFG="$GAME_DIR/reframework/data/coopnet_config.json"
if [ -z "$FRIEND_ID" ]; then
    cur="$(helper peer "$CFG")"
    say ""
    say "Your friend's SteamID64 is the 17-digit number starting with 7656119 (Steam > their profile >"
    say "the number in the profile address, or ask them: this installer shows nothing of yours)."
    say "You can skip it: in the game's main menu, Co-op > Host a session / Find a session needs no SteamID."
    read -r -p "Friend's SteamID64 (Enter to keep: '$cur', or to skip): " FRIEND_ID || FRIEND_ID=""
fi
if [ -n "$FRIEND_ID" ] && ! [[ "$FRIEND_ID" =~ ^7656119[0-9]{10}$ ]]; then
    fail "That doesn't look like a SteamID64 (17 digits starting with 7656119). Run this again."
fi
peer="$(helper config "$CFG" "$HERE/reframework/data/coopnet_config.json" "$FRIEND_ID")"
if [ -n "$peer" ]; then say "Co-op settings saved: Steam mode, friend $peer."
else say "Co-op settings saved: Steam mode, no friend set (use Co-op > sessions in the game)."; fi

# 5. Launch option
say ""
say "ONE STEP LEFT, in Steam: right-click Resident Evil Village > Properties > General > Launch Options, and paste:"
say ""
say "    $LAUNCH_OPTION"
say ""
if command -v wl-copy >/dev/null 2>&1 && printf '%s' "$LAUNCH_OPTION" | wl-copy 2>/dev/null; then say "(It's already copied: just paste it.)"
elif command -v xclip >/dev/null 2>&1 && printf '%s' "$LAUNCH_OPTION" | xclip -selection clipboard 2>/dev/null; then say "(It's already copied: just paste it.)"
fi
say "Without it Proton ignores REFramework and the game starts without the mod."
say "If the mod doesn't start, pick Proton Experimental in Properties > Compatibility and try again."
say ""
say "Then start the game from Steam and load into the game (first or third person)."
say "The first start takes a few minutes longer while REFramework sets itself up."
say "Co-op menu: F9, or press both sticks in (L3 + R3) on a controller or the Steam Deck."
[ "$DOTNET_OK" = 1 ] || warn "Remember: run this again after the game's first start so the network part gets .NET."
