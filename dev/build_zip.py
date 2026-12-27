"""build_zip.py (dev): build the release packages from the current shipped files (no dev tools). Each package carries
REFramework's pinned build in bundled/ (and Microsoft's .NET 10 runtime when BUNDLE_DOTNET is True; otherwise the
installer downloads it from Microsoft, only when it's missing).

    python -I dev/build_zip.py            version from coop8_menu.lua (local VERSION = "0.4.1")

Makes dist/village-coop-v<version>.zip (Windows: Install.cmd) and dist/village-coop-v<version>-linux.tar.gz (Linux /
SteamOS: install-linux.sh, executable). Both unpack to one folder village-coop-v<version>/. Every third-party file an
installer may use is downloaded once into dist/cache/ from its official source (the tests use them too) and must match
the hash pinned below, and each installer must pin the same hashes (it checks them again before using a file). Check
the result with python -I dev/test_installers.py pkg.
"""
import hashlib, io, os, re, tarfile, time, urllib.request, zipfile
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
with open(os.path.join(ROOT, "reframework", "autorun", "coop8_menu.lua"), encoding="utf-8") as f:
    VERSION = re.search(r'local VERSION = "([0-9.]+)"', f.read()).group(1)
NAME = "village-coop-v" + VERSION
DIST = os.environ.get("COOP8_DIST") or os.path.join(ROOT, "dist")      # (elsewhere: a trial build beside a released one)
CACHE = os.path.join(ROOT, "dist", "cache")

REF = "https://github.com/praydog/REFramework-nightly/releases/download/nightly-01480-d8f215acbb7c69edfe959a8c60730f6910b12e52/"
NET = "https://builds.dotnet.microsoft.com/dotnet/Runtime/10.0.15/"
BUNDLE = {   # bundled/<name>: (official download, hash algorithm, hash)
    "REFramework.zip": (REF + "REFramework.zip", "sha256", "0256d8a31f9a8fc6b31ee295ce12a3f348288d316084dd3a2e9c32cee3de9155"),
    "csharp-api.zip": (REF + "csharp-api.zip", "sha256", "326f5801cf77f33ff59cc46a58514f08748a59f11c497e42634734b678558c48"),
    # .NET: hashes from Microsoft's release metadata (dotnet/core release-notes/10.0/releases.json, 10.0.15)
    "dotnet-runtime-10.0.15-win-x64.exe": (NET + "dotnet-runtime-10.0.15-win-x64.exe", "sha512",
        "c202a6721d66f49086e087a58e31c448062b0718fdd66b31807d7b2b31673adae5d3ccb36fc7451e113172ce59913d6c8034a35d5cc1cf6b079d5b544f1f425b"),
    "dotnet-runtime-10.0.15-win-x64.zip": (NET + "dotnet-runtime-10.0.15-win-x64.zip", "sha512",
        "06f0bedd59ae4ac722ada805a6d6bbf605bcdc790c71f59b7003878072902b5cde5dec8c40c0baa81192660d4748e9d79afdbdcb0c0ea9d6b821d0a044c4c6dd"),
}
MOD = ["README.md", "LICENSE", "LICENSE.molded-together", "reframework/data/coopnet_config.json",
       "reframework/plugins/source/CoopNet.cs"]
MOD += ["reframework/autorun/" + f for f in sorted(os.listdir(os.path.join(ROOT, "reframework", "autorun"))) if f.endswith(".lua")]
MOD += ["reframework/data/coop8/" + f for f in sorted(os.listdir(os.path.join(ROOT, "reframework", "data", "coop8"))) if f.endswith(".png")]
# Microsoft's .NET runtime is under Microsoft's .NET Library licence, which lets others redistribute it only on
# conditions for the publisher (pass Microsoft's terms on to users, show a copyright notice, indemnify Microsoft).
# False: not in the packages; the installers download it from Microsoft when it's missing (hash-checked). True: in
# bundled/ as well (only once the publisher accepts those conditions; THIRD-PARTY.txt and INSTALL-*.txt then change).
BUNDLE_DOTNET = False
PACKAGES = [   # (package, its installer, the installer's files, INSTALL.txt from dev/package, the third-party files the
               #  installer may use (it pins their hashes), text line end)
    (NAME + ".zip", "install-village-coop.ps1", ["Install.cmd", "Uninstall.cmd", "Split screen.cmd", "install-village-coop.ps1", "split-screen.ps1"],
     "INSTALL-windows.txt", ["REFramework.zip", "csharp-api.zip", "dotnet-runtime-10.0.15-win-x64.exe"], b"\r\n"),
    (NAME + "-linux.tar.gz", "install-linux.sh", ["install-linux.sh", "uninstall-linux.sh"],
     "INSTALL-linux.txt", ["REFramework.zip", "csharp-api.zip", "dotnet-runtime-10.0.15-win-x64.zip"], b"\n"),
]


def text(f):
    with open(os.path.join(ROOT, f), encoding="utf-8") as fh:
        return fh.read()


def bundled(needs):
    return [n for n in needs if BUNDLE_DOTNET or not n.startswith("dotnet-")]


assert f"v{VERSION} " in text("README.md").splitlines()[0], "README title has another version"
# The installers copy (and remove) the mod by their own lists: those must be exactly the shipped scripts and the
# plugin (final review 2026-11-29: v0.4's two new scripts were packaged but not installed).
SHIPPED = sorted(f for f in MOD if f.startswith(("reframework/autorun/", "reframework/data/coop8/")) or f.endswith("CoopNet.cs"))
for inst, rx in (("install-village-coop.ps1", r'\$OurFiles = @\((.*?)\)'), ("install-linux.sh", r'OUR_FILES=\((.*?)\)')):
    listed = sorted(x.replace("\\", "/") for x in re.findall(r'"([^"]+)"', re.search(rx, text(inst), re.S).group(1)))
    assert listed == SHIPPED, f"{inst} installs {sorted(set(listed) ^ set(SHIPPED))} differently from the package"
for _, pinner, _, _, needs, _ in PACKAGES:
    for b in needs:
        assert BUNDLE[b][2] in text(pinner), f"{pinner} doesn't pin the {BUNDLE[b][1]} of {b}"
# The docs say how .NET arrives; they must match BUNDLE_DOTNET (final review 2026-11-29).
for f, marker in (("dev/package/THIRD-PARTY.txt", "(not in this package)"),
                  ("dev/package/INSTALL-windows.txt", "downloads Microsoft's .NET 10 installer"),
                  ("dev/package/INSTALL-linux.txt", "downloaded from Microsoft")):
    assert (marker in text(f)) != BUNDLE_DOTNET, f"{f} doesn't match BUNDLE_DOTNET = {BUNDLE_DOTNET}: reword it (and README.md)"
for f in ("install-village-coop.ps1", "split-screen.ps1", "Install.cmd", "Uninstall.cmd", "Split screen.cmd"):
    with open(os.path.join(ROOT, f), "rb") as fh:
        assert fh.read().isascii(), f + " must stay ASCII (Windows PowerShell 5.1 reads a file without a BOM as ANSI)"


def digest(path, algo):
    h = hashlib.new(algo)
    with open(path, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def fetch(name):
    """dist/cache/<name>, downloaded from its official source the first time; stops on a hash mismatch."""
    url, algo, want = BUNDLE[name]
    path = os.path.join(CACHE, name)
    if not os.path.isfile(path):
        os.makedirs(CACHE, exist_ok=True)
        print("downloading", url, flush=True)
        req = urllib.request.Request(url, headers={"User-Agent": "village-coop-build"})
        with urllib.request.urlopen(req, timeout=300) as r, open(path + ".part", "wb") as out:
            for b in iter(lambda: r.read(1 << 20), b""):
                out.write(b)
        os.replace(path + ".part", path)
    got = digest(path, algo)
    if got != want:
        os.replace(path, path + ".bad")
        raise SystemExit(f"{name}: {algo} mismatch (got {got}); moved aside to {path}.bad, nothing built")
    return path


def content(arc, src, eol):
    with open(src, "rb") as f:
        data = f.read()
    if arc.endswith(".sh"):
        assert b"\r" not in data, arc + " has Windows line endings"
    if arc.endswith((".txt", ".cmd")):
        data = data.replace(b"\r\n", b"\n").replace(b"\n", eol)
    if arc == "INSTALL.txt":
        data = data.replace(b"{VERSION}", VERSION.encode())
    return data


def mode(arc):
    return 0o755 if arc.endswith(".sh") else 0o644


def build(package, files, install_txt, needs, eol):
    for b in needs:
        fetch(b)                                                       # into the cache: the tests use every one
    items = [(f, os.path.join(ROOT, f)) for f in files + MOD]
    items += [("INSTALL.txt", os.path.join(ROOT, "dev", "package", install_txt)),
              ("THIRD-PARTY.txt", os.path.join(ROOT, "dev", "package", "THIRD-PARTY.txt"))]
    items += [("bundled/" + b, fetch(b)) for b in bundled(needs)]
    out = os.path.join(DIST, package)
    if package.endswith(".zip"):
        with zipfile.ZipFile(out + ".part", "w") as z:
            for arc, src in items:
                info = zipfile.ZipInfo(NAME + "/" + arc, time.localtime(os.path.getmtime(src))[:6])
                # the bundled files are archives / an installer already: stored as they are
                info.compress_type = zipfile.ZIP_STORED if arc.startswith("bundled/") else zipfile.ZIP_DEFLATED
                info.create_system = 3                                   # Unix, so unzip keeps the mode bits
                info.external_attr = (0o100000 | mode(arc)) << 16
                z.writestr(info, content(arc, src, eol))
    else:
        with tarfile.open(out + ".part", "w:gz", format=tarfile.PAX_FORMAT) as t:
            paths = [NAME + "/" + arc for arc, _ in items]
            for d in sorted({"/".join(p.split("/")[:i]) for p in paths for i in range(1, p.count("/") + 1)}):
                ti = tarfile.TarInfo(d)
                ti.type, ti.mode, ti.mtime = tarfile.DIRTYPE, 0o755, int(time.time())
                t.addfile(ti)
            for arc, src in items:
                data = content(arc, src, eol)
                ti = tarfile.TarInfo(NAME + "/" + arc)
                ti.size, ti.mode, ti.mtime = len(data), mode(arc), int(os.path.getmtime(src))
                ti.uname = ti.gname = ""
                t.addfile(ti, io.BytesIO(data))
    os.replace(out + ".part", out)
    print(f"{out}: {len(items)} files, {os.path.getsize(out) / 1e6:.1f} MB", flush=True)


os.makedirs(DIST, exist_ok=True)
for package, _, files, install_txt, needs, eol in PACKAGES:
    build(package, files, install_txt, needs, eol)
