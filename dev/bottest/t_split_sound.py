"""t_split_sound.py (dev test, both games at the main menu, fresh_split.sh): music and voices come from player 1's game only, effects from both; "both": all
from both. The player's options stay. Loudness from Windows' own meter (it reads a muted game too).
    python -I -X utf8 t_split_sound.py"""
import json, os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import start_pair as sp, v8bots  # noqa: E402

rows = []
def check(what, ok, detail=""):
    rows.append(bool(ok)); print(("PASS " if ok else "FAIL ") + what + ("" if ok else f": {detail}"), flush=True)
def lua(c, code):
    ok, r = v8bots.lua(c, code); return r if ok else "LUA ERROR " + str(r)
def loud(c, ms=3000):
    r = subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", os.path.join(HERE, "peak.ps1"), "-Id", str(sp.copy_pids()[c]), "-Ms", str(ms)], capture_output=True, text=True)
    return float(r.stdout.strip() or -9)
# what the engine has as seen over 40 frames right before it's used (the game writes its own numbers every frame)
SEEN = """SND_SEEN = { n = 0 } local gen = os.clock() SND_GEN = gen
re.on_pre_application_entry('EndRendering', function() if SND_GEN ~= gen or SND_SEEN.n >= 40 then return end SND_SEEN.n = SND_SEEN.n + 1
    local td, w = sdk.find_type_definition('via.wwise.WwiseManager'), sdk.get_native_singleton('via.wwise.WwiseManager')
    for _, k in ipairs({ 'Dialog', 'Music', 'SE', 'System' }) do local v = sdk.call_native_func(w, td, 'get_Volume' .. k) SND_SEEN[k] = SND_SEEN[k] or v if SND_SEEN[k] ~= v then SND_SEEN[k] = -1 end end
end) return 1"""
def seen(c):
    lua(c, SEEN); time.sleep(2)
    return [float(x) for x in lua(c, "local s = SND_SEEN return string.format('%.1f %.1f %.1f %.1f', s.Dialog, s.Music, s.SE, s.System)").split()]
OPTS = "local g, d = sdk.get_managed_singleton('app.GameOptionManager'), sdk.find_type_definition('app.GameOptionDefineNames') local o = {} for _, f in ipairs({ 'VolumeBGM', 'VolumeSE', 'VolumeSystem' }) do o[#o + 1] = tostring(g:call('getSingleValue', d:get_field(f):get_data(nil))) end return table.concat(o, ' ')"
def sound(c, how):
    p = os.path.join(v8bots.data_dir(c), "coop8_split.txt")
    t = dict(l.split("=", 1) for l in open(p).read().split()); t.update(sound=how, time=str(int(time.time()))); t.pop("end")
    with open(p, "w", newline="\n") as f: f.write("".join(f"{k}={v}\n" for k, v in t.items()) + "end=1\n")
    time.sleep(1.6)

opts = {c: lua(c, OPTS) for c in "AB"}
sound("B", "p1")      # (player 1's game is an ordinary one: nothing is taken from it)
a, b = seen("A"), seen("B")
check("player 1 hears everything", a == [10.0] * 4, a)
check("player 2's game: no voices, no music, effects as they were", b == [0.0, 0.0, 10.0, 10.0], b)
sound("B", "both"); time.sleep(1); full = loud("B"); b = seen("B")
check("'everything from both': all of it again", b == [10.0] * 4, b)
sound("B", "p1"); time.sleep(2); less = loud("B")
check("and it's really quieter (the menu's music)", 0 <= less < full * 0.7, (full, less))
r = {c: lua(c, OPTS) for c in "AB"}
check("the players' own volume options are as they were", r == opts, (opts, r))
print(f"split sound {sum(rows)}/{len(rows)}"); sys.exit(0 if all(rows) else 1)
