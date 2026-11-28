"""build_zip.py (dev): rebuild dist/village-coop-v0.2.zip from the current shipped files (no dev tools)."""
import os, zipfile
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NAME = "village-coop-v0.2"
FILES = ["install-village-coop.ps1", "Install.cmd", "Uninstall.cmd", "LICENSE", "LICENSE.molded-together", "README.md",
         "reframework/data/coopnet_config.json", "reframework/plugins/source/CoopNet.cs"]
FILES += ["reframework/autorun/" + f for f in sorted(os.listdir(os.path.join(ROOT, "reframework", "autorun"))) if f.endswith(".lua")]
out = os.path.join(ROOT, "dist", NAME + ".zip")
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for f in FILES:
        z.write(os.path.join(ROOT, f), NAME + "/" + f)
print(out, len(FILES), "files")
