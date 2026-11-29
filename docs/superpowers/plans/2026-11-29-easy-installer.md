# Easy installer Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** per-platform packages that carry REFramework and .NET, a Windows install that is one double-click with
.NET installed automatically, and in-place updates from any older version with no questions; released as v0.4.1.

**Architecture:** `dev/build_zip.py` fetches the pinned third-party files into a git-ignored cache (hash-checked) and
builds a Windows zip and a Linux tar, each with a `bundled/` folder. The installers use `bundled/` when it is there
(today's `-ZipDir` / `--zip-dir` path) and fall back to downloading in a git checkout. `dev/test_installers.py` runs
the real installers from an unpacked package against stand-in game folders.

**Tech Stack:** PowerShell 5.1 (install-village-coop.ps1), bash + python3 (install-linux.sh), Python 3 (build, tests).

**Spec:** `docs/superpowers/specs/2026-11-29-easy-installer-design.md`

## Global Constraints

- REFramework nightly-01433, unchanged: REFramework.zip SHA-256 `b3ff4f49...96b3`, csharp-api.zip `87a909fe...629b`,
  dinput8.dll `cb1acc11...98a` (the full values are in the installers today).
- .NET 10.0.15 for Windows x64 from builds.dotnet.microsoft.com:
  `dotnet-runtime-10.0.15-win-x64.exe` SHA-512
  `c202a6721d66f49086e087a58e31c448062b0718fdd66b31807d7b2b31673adae5d3ccb36fc7451e113172ce59913d6c8034a35d5cc1cf6b079d5b544f1f425b`;
  `dotnet-runtime-10.0.15-win-x64.zip` SHA-512 `06f0bedd...c6dd` (already pinned in install-linux.sh).
- Every bundled file is hash-checked by the installer before use; the .NET installer runs elevated, so a mismatch
  means it is never started.
- No binaries in git: the cache is `dist/cache/` (dist/ is ignored).
- Versions: the package's is coop8_menu.lua's `local VERSION = "..."`. An installed game's is
  `reframework/data/village-coop-version.txt` (one line, written by every install from v0.4.1 on, removed by uninstall)
  and, when that file is missing (v0.2 to v0.4 installs), the installed coop8_menu.lua's VERSION line. No coop8
  scripts installed = a fresh install.
- Settings (`reframework/data/coopnet_config.json`, `coop8_menu.json`) are never overwritten on an update.
- Packages: `village-coop-v<ver>.zip` (Windows) and `village-coop-v<ver>-linux.tar.gz`, one folder
  `village-coop-v<ver>/` inside each.

## Review Focus

1. Install.cmd double-clicked inside the zip without unzipping: a clear "unzip first" message, nothing changed.
2. The .NET installer's permission prompt is declined or the install fails: the mod is still installed, the message
   says how to get .NET, and running Install.cmd again tries again.
3. Updating an older install that has a friend's SteamID: the id is kept and nothing is asked.
4. Another mod's dinput8.dll in the game folder: still asks before replacing (backup kept), as today.
5. A damaged or swapped bundled file (.NET installer above all): hash mismatch, not used, nothing run.

---

### Task 1: The packages carry everything

**Files:**
- Modify: `dev/build_zip.py`
- Create: `dev/package/INSTALL-windows.txt`, `dev/package/INSTALL-linux.txt`, `dev/package/THIRD-PARTY.txt`

**Interfaces:**
- Produces: `dist/village-coop-v<ver>.zip` with `Install.cmd`, `Uninstall.cmd`, `install-village-coop.ps1`,
  `INSTALL.txt` (from INSTALL-windows.txt), `bundled/REFramework.zip`, `bundled/csharp-api.zip`,
  `bundled/dotnet-runtime-10.0.15-win-x64.exe`; `dist/village-coop-v<ver>-linux.tar.gz` with `install-linux.sh`,
  `uninstall-linux.sh`, `INSTALL.txt` (from INSTALL-linux.txt), `bundled/REFramework.zip`, `bundled/csharp-api.zip`,
  `bundled/dotnet-runtime-10.0.15-win-x64.zip`. Both: README.md, LICENSE, LICENSE.molded-together, THIRD-PARTY.txt,
  the mod (`reframework/...`).

- [ ] **Step 1:** In build_zip.py, a `BUNDLE` table (name, url, algo, hash) and `fetch(name)` that downloads into
  `dist/cache/` once and stops on a hash mismatch; per-platform file lists as above; the installer-list check stays.
- [ ] **Step 2:** INSTALL-windows.txt (Extract All, double-click Install.cmd, start the game), INSTALL-linux.txt
  (extract, `bash install-linux.sh`, the launch option), THIRD-PARTY.txt (REFramework MIT praydog, its release URL;
  .NET MIT Microsoft, its URL; what each is for).
- [ ] **Step 3:** Run `python -I dev/build_zip.py`. Expected: both packages, the Windows one about 50 MB, listing
  checked by a short Python check (the bundled names present, no Linux scripts in the zip, no .bat/.ps1 in the tar).
- [ ] **Step 4:** Commit (`Packages carry REFramework and .NET (no downloads while installing)`).

### Task 2: Windows: one double-click, .NET installed, updates in place

**Files:**
- Modify: `install-village-coop.ps1`
- Create: `dev/test_installers.py`

**Interfaces:**
- Consumes: Task 1's packages.
- Produces: switches `-GameDir`, `-ZipDir`, `-FriendId`, `-Uninstall`, `-NoPause` (as today), and for the tests only:
  `-TestNoDotnet` (pretend .NET 10 is missing), `-TestDotnetExit <int>` (don't start the .NET installer; pretend it
  exited with that code; 0 when not given in a test run). Output lines the tests read: `Installing village-coop v<new>`
  / `Updating village-coop v<old> -> v<new>` / `Reinstalling village-coop v<new>` (same version), `.NET 10 runtime:
  found.`, `.NET 10 runtime installed.`, `Removed old <file>`. Writes the version file (Global Constraints).
- Behaviour (design): bundled first; run inside the zip -> "unzip first" fail; .NET missing -> the bundled installer
  (`/install /passive /norestart`, elevated) after its SHA-512 check; exit 0 or 3010 = installed; 1602 or a declined
  prompt = "cancelled" message, install goes on; anything else = message with https://dotnet.microsoft.com/download/dotnet/10.0;
  old `coop8_*.lua` not in `$OurFiles` removed; no SteamID question.

- [ ] **Step 1: Write the failing tests** in dev/test_installers.py (unpacks the built zip to a temp folder; each
  game folder is a temp folder with an empty re8.exe), PASS/FAIL lines:
  `win_fresh` (exit 0; "Installing village-coop v0.4.1"; dinput8.dll hash ours; the 14 scripts + CoopNet.cs; config
  mode steam, no peer; version file "0.4.1"; with `-TestNoDotnet -TestDotnetExit 0`: ".NET 10 runtime installed."),
  `win_update_v03` (a game folder with ours dinput8.dll, the v0.3 scripts with VERSION "0.3", `coop8_old.lua`, a
  config with peerSteamId 76561198000000002: "Updating village-coop v0.3 -> v0.4.1", coop8_old.lua gone, peer kept,
  version file "0.4.1", no input needed (stdin closed)); `win_rerun` (win_fresh's folder again: "Reinstalling"),
  `win_dotnet_cancelled` (`-TestNoDotnet -TestDotnetExit 1602`: exit 0, mod installed, "cancelled" in the output),
  `win_from_inside_zip` (install-village-coop.ps1 alone in an empty folder: exit 1, "Extract All" in the output),
  `win_foreign_dinput` (another dinput8.dll, stdin "n": exit 1, "nothing was changed", the old dll untouched),
  `win_tampered_dotnet` (the bundled .exe changed by one byte, `-TestNoDotnet`: mismatch message, not run),
  `win_uninstall` (our files, the version file and dinput8.dll gone, config left).
- [ ] **Step 2:** Run `python -I dev/test_installers.py win`. Expected: FAIL (today's installer asks the SteamID,
  downloads, has no switches).
- [ ] **Step 3:** Implement in install-village-coop.ps1.
- [ ] **Step 4:** Run `python -I dev/test_installers.py win`. Expected: all PASS.
- [ ] **Step 5:** Commit (`Windows installer: one double-click, .NET installed when missing, updates in place`).

### Task 3: Linux: the same

**Files:**
- Modify: `install-linux.sh`, `dev/test_installers.py`

**Interfaces:**
- Consumes: Task 1's tar; Task 2's test harness.
- Produces: same messages as Task 2 (`Installing ...` / `Updating ... -> ...`, `Removed old <file>`); `bundled/` used
  by default; no SteamID question; the launch-option step as today.

- [ ] **Step 1: Write the failing tests** `lin_fresh` (a stand-in Steam library: `<tmp>/steamapps/common/<game>/re8.exe`
  and `<tmp>/steamapps/compatdata/1196590/pfx/drive_c`: exit 0, .NET put into the prefix from `bundled/`, the mod
  files, config) and `lin_update_v03` (as win_update_v03), run with Git Bash.
- [ ] **Step 2:** Run `python -I dev/test_installers.py lin`. Expected: FAIL.
- [ ] **Step 3:** Implement in install-linux.sh.
- [ ] **Step 4:** Run `python -I dev/test_installers.py`. Expected: all PASS (win and lin).
- [ ] **Step 5:** Commit (`Linux installer: bundled files, updates in place, no SteamID question`).

### Task 4: Release v0.4.1

**Files:**
- Modify: `reframework/autorun/coop8_menu.lua` (`local VERSION = "0.4.1"`), `README.md` (title v0.4.1; install
  sections: unzip + Install.cmd, .NET automatic, no SteamID, updating = running the new installer; Linux tar name),
  `SYNC_STATUS.md` (a line on the installers); Create: `dev/release_notes_v0.4.1.md`

- [ ] **Step 1:** Docs and version; `python -I dev/build_zip.py`; `python -I dev/test_installers.py` all PASS on the
  final packages; commit.
- [ ] **Step 2:** The owner's game closed -> back it up, run the new installer on it for real (`-NoPause`): expected
  "Updating village-coop v0.4 -> v0.4.1", nothing asked, files match the package by hash.
- [ ] **Step 3:** Push main; `gh release create v0.4.1` with both packages and the notes (owner asked for the release).
