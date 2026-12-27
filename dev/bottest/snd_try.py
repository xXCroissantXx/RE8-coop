"""snd_try.py (dev only): python -I snd_try.py A Music=0 ... : sets, says what the engine says, and the mean loudness before and after (4 s each)"""
import subprocess, sys, time, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import start_pair as sp, v8bots  # noqa: E402
c = sys.argv[1]; pid = sp.copy_pids()[c]
def loud(ms=4000):
    return subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "peak.ps1", "-Id", str(pid), "-Ms", str(ms)], capture_output=True, text=True).stdout.strip()
print("before", loud())
for a in sys.argv[2:]:
    kv = ", ".join("%s = %.1f" % (k, float(v)) for k, v in (x.split("=") for x in a.split(",")))
    print(a, "|", v8bots.lua(c, "SND_V = { %s } return 1" % kv)[0], v8bots.lua(c, open("snip/snd_set.lua", encoding="utf-8").read())[1]); time.sleep(1); print("  after", loud())
