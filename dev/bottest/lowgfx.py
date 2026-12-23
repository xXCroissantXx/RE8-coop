"""lowgfx.py (dev only): the test copies' graphics at their lowest, for four games on one PC (config.ini; the copies closed).
    python -I lowgfx.py on|off      off: each copy's own config.ini back (kept beside it as config.ini.full)"""
import os, re, shutil, sys
# (the textures: snip/_lowtex.lua, in the running game: config.ini's TextureQuality changes nothing. Without it four games filled a 16 GB card:
# Windows took the device away and a game crashed in its drawing, three times, 2026-12-23)
LOW = {"MeshQuality": "LOWEST", "ShadowQuality": "LOWEST", "TransparentBufferQuality": "LOWEST", "ImageQualityRate": "0.5", "AOSetting": "OFF",
       "SSRSetting": "false", "SSSSSetting": "OFF", "ContactShadowSetting": "OFF", "BloomEnable": "false", "LensFlareEnable": "false",
       "DepthOfFiledEnable": "false", "SamplerQuality": "Bilinear"}
for d in (r"C:\RE8-coop-test2", r"C:\RE8-coop-test", r"C:\RE8-coop-test3", r"C:\RE8-coop-test4"):
    p = os.path.join(d, "config.ini"); full = p + ".full"
    if not os.path.exists(p):
        continue
    if sys.argv[1] == "on":
        if not os.path.exists(full):
            shutil.copy2(p, full)
        s = open(full, encoding="utf-8", errors="surrogateescape", newline="").read()
        for k, v in LOW.items():
            s = re.sub(r"(?m)^(%s=)[^\r\n]*" % k, lambda m: m.group(1) + v, s)
        open(p, "w", encoding="utf-8", errors="surrogateescape", newline="").write(s)
        print(d, "low")
    elif os.path.exists(full):
        os.replace(full, p); print(d, "back")
