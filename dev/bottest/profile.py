"""profile.py (dev only): time every coop8 callback in copy A.

    python -I profile.py [seconds, default 30]

Copies A's coop8 scripts into A's reframework/data/prof/, then (over the bridge) wraps re.on_frame,
re.on_pre_application_entry, re.on_application_entry and sdk.hook so the callbacks registered next are timed, and
re-runs each script from that copy (each script's generation number makes its old callbacks idle). After `seconds`
it prints the time each script's callbacks took, per frame, worst first. Copy A keeps the timed scripts until it is
restarted.
"""
import os, shutil, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots

SETUP = r"""
PROF = PROF or {}
PROF.t, PROF.n, PROF.mx, PROF.sp = {}, {}, {}, {}
-- (a second run in the same game wraps REFramework's own functions again, not the first run's wrappers)
if PROF.orig then re.on_frame, re.on_pre_application_entry, re.on_application_entry, sdk.hook = PROF.orig.frame, PROF.orig.pre, PROF.orig.post, PROF.orig.hook end
do
    PROF.orig = { frame = re.on_frame, pre = re.on_pre_application_entry, post = re.on_application_entry, hook = sdk.hook }
    local function timed(key, f)
        if type(f) ~= "function" then return f end
        return function(...)
            local t0 = os.clock()
            local a, b, c = f(...)
            local dt = os.clock() - t0
            PROF.t[key] = (PROF.t[key] or 0) + dt
            PROF.n[key] = (PROF.n[key] or 0) + 1
            if dt > (PROF.mx[key] or 0) then PROF.mx[key] = dt end
            if dt > 0.004 then PROF.sp[key] = (PROF.sp[key] or 0) + 1 end     -- (a call over 4 ms: a hitch)
            return a, b, c
        end
    end
    re.on_frame = function(f) return PROF.orig.frame(timed(tostring(PROF.cur) .. " frame", f)) end
    re.on_pre_application_entry = function(e, f) return PROF.orig.pre(e, timed(tostring(PROF.cur) .. " pre " .. e, f)) end
    re.on_application_entry = function(e, f) return PROF.orig.post(e, timed(tostring(PROF.cur) .. " post " .. e, f)) end
    sdk.hook = function(m, pre, post, ...)
        local name = tostring(PROF.cur) .. " hook " .. tostring(m and m.get_name and m:get_name())
        return PROF.orig.hook(m, timed(name .. " pre", pre), timed(name .. " post", post), ...)
    end
end
if not PROF.counter then PROF.counter = true PROF.cur = 'prof' re.on_frame(function() PROF.frames = (PROF.frames or 0) + 1 end) end
local out = {}
for _, name in ipairs({ NAMES }) do
    PROF.cur = name
    local code = fs.read("prof/" .. name .. ".lua")
    local f, err = load(code, "@" .. name)
    if not f then out[#out + 1] = name .. " LOAD " .. tostring(err)
    else local ok, e = pcall(f) out[#out + 1] = name .. (ok and " ok" or (" ERROR " .. tostring(e))) end
end
PROF.cur = "?"
return table.concat(out, ", ")
"""
START = "PROF.t, PROF.n, PROF.mx, PROF.sp, PROF.frames = {}, {}, {}, {}, 0 PROF.t0 = os.clock() return 'counting'"
READ = r"""
local rows = {}
for k, v in pairs(PROF.t) do rows[#rows + 1] = { k, v } end
table.sort(rows, function(a, b) return a[2] > b[2] end)
local f = math.max(PROF.frames, 1)
local out = { string.format("%d frames in %.0f s", PROF.frames, os.clock() - PROF.t0) }
local per = {}
for _, r in ipairs(rows) do
    local script = r[1]:match("^(%S+)")
    per[script] = (per[script] or 0) + r[2]
    out[#out + 1] = string.format("  %-52s %7.3f ms per frame  (%d calls, worst %.1f ms, %d over 4 ms)", r[1], r[2] * 1000 / f,
        PROF.n[r[1]], (PROF.mx[r[1]] or 0) * 1000, PROF.sp[r[1]] or 0)
end
local tot = 0
local ps = {}
for s, v in pairs(per) do ps[#ps + 1] = { s, v } tot = tot + v end
table.sort(ps, function(a, b) return a[2] > b[2] end)
out[#out + 1] = "per script:"
for _, p in ipairs(ps) do out[#out + 1] = string.format("  %-16s %7.3f ms per frame", p[1], p[2] * 1000 / f) end
out[#out + 1] = string.format("  %-16s %7.3f ms per frame", "ALL", tot * 1000 / f)
return table.concat(out, "\n")
"""


def main(argv):
    secs = int(argv[1]) if len(argv) > 1 else 30
    a = v8bots.COPIES["A"]
    src, dst = os.path.join(a, "reframework", "autorun"), os.path.join(a, "reframework", "data", "prof")
    os.makedirs(dst, exist_ok=True)
    # only the shipped scripts: the dev bridge reloaded would run the same request again, and load everything again
    shipped = os.path.join(HERE, "..", "..", "reframework", "autorun")
    names = sorted(f[:-4] for f in os.listdir(shipped) if f.startswith("coop8_") and f.endswith(".lua"))
    for n in names:
        shutil.copy(os.path.join(src, n + ".lua"), os.path.join(dst, n + ".lua"))
    ok, r = v8bots.lua("A", SETUP.replace("NAMES", ",".join('"%s"' % n for n in names)), 60)
    print("reloaded:", r)
    time.sleep(10)                       # let the reload's one-off work (re-sync, scans) pass
    v8bots.lua("A", START, 15)
    time.sleep(secs)
    ok, r = v8bots.lua("A", READ, 15)
    print(r)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
