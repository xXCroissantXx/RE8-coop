"""build_zip.py (dev): build the release packages from the current shipped files (no dev tools).

    python -I dev/build_zip.py            version from coop8_menu.lua (local VERSION = "0.3")

Makes dist/village-coop-v<version>.zip (Windows, and everything) and dist/village-coop-v<version>-linux.tar.gz
(Linux / SteamOS: the same files, the .sh scripts executable). Both unpack to one folder village-coop-v<version>/.
"""
import io, os, re, tarfile, time, zipfile
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
with open(os.path.join(ROOT, "reframework", "autorun", "coop8_menu.lua"), encoding="utf-8") as f:
    VERSION = re.search(r'local VERSION = "([0-9.]+)"', f.read()).group(1)
NAME = "village-coop-v" + VERSION
FILES = ["install-village-coop.ps1", "Install.cmd", "Uninstall.cmd", "install-linux.sh", "uninstall-linux.sh",
         "LICENSE", "LICENSE.molded-together", "README.md",
         "reframework/data/coopnet_config.json", "reframework/plugins/source/CoopNet.cs"]
FILES += ["reframework/autorun/" + f for f in sorted(os.listdir(os.path.join(ROOT, "reframework", "autorun"))) if f.endswith(".lua")]
with open(os.path.join(ROOT, "README.md"), encoding="utf-8") as f:
    assert f"v{VERSION} " in f.readline(), "README title has another version"


def read(f):
    data = open(os.path.join(ROOT, f), "rb").read()
    if f.endswith(".sh"):
        assert b"\r" not in data, f + " has Windows line endings"
    return data


def mode(f):
    return 0o755 if f.endswith(".sh") else 0o644


out = os.path.join(ROOT, "dist", NAME + ".zip")
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for f in FILES:
        info = zipfile.ZipInfo(NAME + "/" + f, time.localtime(os.path.getmtime(os.path.join(ROOT, f)))[:6])
        info.compress_type = zipfile.ZIP_DEFLATED
        info.create_system = 3                                       # Unix, so Linux unzip keeps the mode bits
        info.external_attr = (0o100000 | mode(f)) << 16
        z.writestr(info, read(f))
print(out, len(FILES), "files")

tgz = os.path.join(ROOT, "dist", NAME + "-linux.tar.gz")
with tarfile.open(tgz, "w:gz", format=tarfile.PAX_FORMAT) as t:
    dirs = sorted({"/".join((NAME + "/" + f).split("/")[:i]) for f in FILES for i in range(1, (NAME + "/" + f).count("/") + 1)})
    for d in dirs:
        ti = tarfile.TarInfo(d)
        ti.type, ti.mode, ti.mtime = tarfile.DIRTYPE, 0o755, int(time.time())
        t.addfile(ti)
    for f in FILES:
        data = read(f)
        ti = tarfile.TarInfo(NAME + "/" + f)
        ti.size, ti.mode, ti.mtime = len(data), mode(f), int(os.path.getmtime(os.path.join(ROOT, f)))
        ti.uname = ti.gname = ""
        t.addfile(ti, io.BytesIO(data))
print(tgz, len(FILES), "files")
