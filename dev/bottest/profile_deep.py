"""profile_deep.py (dev only): time every function inside the coop8 scripts in copy A (inclusive times, worst first).

    python -I profile_deep.py [seconds] [script without coop8_ ...]        (default: 20 s, every script)

Run on a fresh copy A. The scripts are run again (their old callbacks go idle) while REFramework's own registering functions note
the callbacks; then every Lua function reachable from those through upvalues is replaced, in its cell, by a timed one. A
function's time holds that of the ones it calls. `safe` / `log` are left alone. Copy A keeps the timed scripts until restarted.
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots

SETUP = r"""
DP = { t = {}, n = {}, mx = {}, cbs = {}, done = {}, frames = 0 }
local names = { NAMES }
local of, op, oa = re.on_frame, re.on_pre_application_entry, re.on_application_entry
local cur
local function note(kind, f) local h = { f = f, who = cur .. " " .. kind } DP.cbs[#DP.cbs + 1] = h return function(...) return h.f(...) end end
re.on_frame = function(f) return of(note("frame", f)) end
re.on_pre_application_entry = function(e, f) return op(e, note("pre " .. e, f)) end
re.on_application_entry = function(e, f) return oa(e, note("post " .. e, f)) end
local out = {}
for _, n in ipairs(names) do
    cur = n
    local fh = io.open("prof/" .. n .. ".lua", "rb") local code = fh:read("a") fh:close()
    local f, err = load(code, "@" .. n)
    if f then local ok, e = pcall(f) if not ok then out[#out + 1] = n .. " " .. tostring(e) end else out[#out + 1] = n .. " " .. tostring(err) end
end
re.on_frame, re.on_pre_application_entry, re.on_application_entry = of, op, oa
local skip = { safe = true, log = true, read = true, T = true, near = true }
local wrapped = {}
local function wrap(name, f)
    if wrapped[f] then return wrapped[f] end
    local key = name
    local w = function(...)
        local t0 = os.clock()
        local r = table.pack(pcall(f, ...))
        local dt = os.clock() - t0
        DP.t[key], DP.n[key] = (DP.t[key] or 0) + dt, (DP.n[key] or 0) + 1
        if dt > (DP.mx[key] or 0) then DP.mx[key] = dt end
        if not r[1] then error(r[2], 0) end
        return table.unpack(r, 2, r.n)
    end
    wrapped[f] = w wrapped[w] = w
    return w
end
local seen = {}
local function walk(f, depth)
    if seen[f] or depth > 9 then return end
    seen[f] = true
    local src = debug.getinfo(f, "S").source
    for i = 1, 255 do
        local n, v = debug.getupvalue(f, i)
        if not n then break end
        if type(v) == "function" and not skip[n] and not wrapped[v] then
            local info = debug.getinfo(v, "S")
            if info.what == "Lua" and info.source:find("coop8_", 1, true) then
                walk(v, depth + 1)
                debug.setupvalue(f, i, wrap(info.source:gsub("@coop8_", "") .. ":" .. n .. ":" .. info.linedefined, v))
            end
        elseif type(v) == "function" and wrapped[v] and wrapped[v] ~= v then debug.setupvalue(f, i, wrapped[v]) end
    end
end
for _, h in ipairs(DP.cbs) do walk(h.f, 0) h.f = wrap(h.who .. ":" .. debug.getinfo(h.f, "S").linedefined, h.f) end
for k, v in pairs(_G) do                               -- the scripts' global functions, called by name
    if type(k) == "string" and k:find("^coop8_") and type(v) == "function" and not wrapped[v] then
        local info = debug.getinfo(v, "S")
        if info.source:find("coop8_", 1, true) then walk(v, 0) _G[k] = wrap("G:" .. k, v) end
    end
end
for _, t in ipairs({ coop8_snapshot_providers or {}, coop8_snapshot_handlers or {}, coop8_event_handlers or {} }) do
    for i, f in ipairs(t) do walk(f, 0) t[i] = wrap("list:" .. debug.getinfo(f, "S").source .. ":" .. debug.getinfo(f, "S").linedefined, f) end
end
re.on_frame(function() DP.frames = DP.frames + 1 end)
return "ok " .. #DP.cbs .. " callbacks " .. table.concat(out, ", ")
"""
START = "DP.t, DP.n, DP.mx, DP.frames, DP.t0 = {}, {}, {}, 0, os.clock() return 1"
READ = r"""
local rows, f = {}, math.max(1, DP.frames)
for k, v in pairs(DP.t) do rows[#rows + 1] = { k, v } end
table.sort(rows, function(a, b) return a[2] > b[2] end)
local out = { f .. " frames" }
for i = 1, #rows do local r = rows[i] if i <= 90 or (DP.mx[r[1]] or 0) >= 0.005 then
    out[#out + 1] = string.format("%-58s %6.3f ms/frame %8.1f calls/frame  worst %.0f ms", r[1], r[2] * 1000 / f, DP.n[r[1]] / f, (DP.mx[r[1]] or 0) * 1000) end end
return table.concat(out, "\n")
"""


def main(argv):
    secs = int(argv[1]) if len(argv) > 1 else 20
    shipped = os.path.join(HERE, "..", "..", "reframework", "autorun")
    names = ["coop8_" + a for a in argv[2:]] or sorted(f[:-4] for f in os.listdir(shipped) if f.startswith("coop8_") and f.endswith(".lua"))
    dst = os.path.join(v8bots.COPIES["A"], "reframework", "data", "prof")
    os.makedirs(dst, exist_ok=True)
    for n in names:
        open(os.path.join(dst, n + ".lua"), "wb").write(open(os.path.join(shipped, n + ".lua"), "rb").read())
    print(v8bots.lua("A", SETUP.replace("NAMES", ",".join('"%s"' % n for n in names)), 60)[1])
    time.sleep(8)
    v8bots.lua("A", START, 15)
    time.sleep(secs)
    print(v8bots.lua("A", READ, 15)[1])


if __name__ == "__main__":
    main(sys.argv)
