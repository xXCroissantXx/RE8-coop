"""build_zip.py (dev): rebuild dist/village-coop-v0.2.zip from the current shipped files (no dev tools)."""
import os, time, zipfile
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NAME = "village-coop-v0.2"
FILES = ["install-village-coop.ps1", "Install.cmd", "Uninstall.cmd", "install-linux.sh", "uninstall-linux.sh",
         "LICENSE", "LICENSE.molded-together", "README.md",
         "reframework/data/coopnet_config.json", "reframework/plugins/source/CoopNet.cs"]
FILES += ["reframework/autorun/" + f for f in sorted(os.listdir(os.path.join(ROOT, "reframework", "autorun"))) if f.endswith(".lua")]
out = os.path.join(ROOT, "dist", NAME + ".zip")
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for f in FILES:
        data = open(os.path.join(ROOT, f), "rb").read()
        if f.endswith(".sh"):
            assert b"\r" not in data, f + " has Windows line endings"
        info = zipfile.ZipInfo(NAME + "/" + f, time.localtime(os.path.getmtime(os.path.join(ROOT, f)))[:6])
        info.compress_type = zipfile.ZIP_DEFLATED
        info.create_system = 3                                       # Unix, so Linux unzip keeps the mode bits
        info.external_attr = (0o100755 if f.endswith(".sh") else 0o100644) << 16
        z.writestr(info, data)
print(out, len(FILES), "files")
