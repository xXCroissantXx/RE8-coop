-- t_offset_window.lua (dev test, owner's friend 2026-12-20: "the lycans animations not being totally sync like they were
-- playing an idle animation for certain actions"). The friend's things are drawn at our clock minus the offset (our
-- clock minus theirs, the smallest seen) minus DELAY. Kept as the smallest ever seen, creeping up 0.5 ms a second, one
-- sample with too small a gap (a clock that jumped at a load or a hitch) pinned it for many minutes: bots after a long
-- run, the drawn moment 0.3 s past everything the friend had sent, so a lycan's held grab poses were thrown away as they
-- came and its copy played its own clip (an idle), the friend's body its own clips. Now the smallest of the last
-- OFFSET_WINDOW (10) s: a real drop is taken at once, a wrong one is gone within the window.
local f = coop8_ghost_offset_step
if not f then return "FAIL coop8_ghost_offset_step missing" end
local bad, n = {}, 0
local function want(what, got, w)
    n = n + 1
    if got == nil or math.abs(got - w) > 1e-6 then bad[#bad + 1] = string.format("%s: %s (want %.3f)", what, tostring(got), w) end
end
local st, off = {}, nil
for i = 0, 300 do off = f(st, 100 + i / 30, 5.10 + (i % 3) * 0.01) end
want("steady", off, 5.10)
off = f(st, 110.05, 4.60)                                  -- one wrong sample, 0.5 s small
want("a small one is taken at once", off, 4.60)
for i = 1, 30 * 12 do off = f(st, 110.05 + i / 30, 5.10 + (i % 3) * 0.01) end
want("gone within the window", off, 5.10)
for i = 1, 30 * 3 do off = f(st, 122.1 + i / 30, 5.05) end
want("a real drop at once", off, 5.05)
for i = 1, 30 * 12 do off = f(st, 125.2 + i / 30, 5.30) end
want("a real rise within the window", off, 5.30)
off = f({}, 1.0, 2.0)
want("first sample", off, 2.0)
return (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (#bad > 0 and " | " .. table.concat(bad, " | ") or "")
