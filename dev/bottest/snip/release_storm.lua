-- dev stress (2026-12-21): objects the ENGINE lets go of inside re.on_frame (REFramework issue #1910). A new array is
-- stored into a kept array and taken out again: the second store is the engine's last release. Outside an engine frame
-- it frees the array (and its page) at once, while the thread still allocates from that page.
-- STORM_N pairs a frame; STORM_MODE "release" (the above) or "control" (the same arrays made and stored, each into its
-- own slot of a ring that is never emptied by a nil store ... the ring's old array goes when the next takes its slot,
-- STORM_KEEP frames later). STORM_AT "on_frame" / an application entry's name. Progress goes to the log.
STORM = STORM or { gen = 0 }
STORM.gen = STORM.gen + 1
local gen = STORM.gen
STORM.pairs, STORM.at_once, STORM.frames = 0, 0, 0
local n, mode, at = STORM_N or 100, STORM_MODE or "release", STORM_AT or "on_frame"
local keep = mode == "control" and (STORM_KEEP or 30) or 1
local kept = sdk.create_managed_array("System.Object", n * keep):add_ref_permanent()
local set = sdk.find_type_definition("System.Array"):get_method("SetValue(System.Object, System.Int32)")
if not set then return "no SetValue" end
STORM.kept = kept
local function tick()
    if not STORM or STORM.gen ~= gen then return end
    local f = STORM.frames
    if f % 60 == 0 then log.info(string.format("[storm] %s frame %d pairs %d freed at once %d", mode, f, STORM.pairs, STORM.at_once)) end
    STORM.frames = f + 1
    for i = 0, n - 1 do
        local a = sdk.create_managed_array("System.Byte", 16)
        if mode == "control" then set:call(kept, a, (f % keep) * n + i)
        else
            set:call(kept, a, i)
            set:call(kept, nil, i)
            if i == 0 and STORM_LOOK then          -- (off: a look at the freed array could be the crash itself)
                local ok, c = pcall(a.get_reference_count, a)
                if ok and c == 0 then STORM.at_once = STORM.at_once + 1 end
            end
        end
        STORM.pairs = STORM.pairs + 1
    end
end
if at == "on_frame" then re.on_frame(tick) else re.on_application_entry(at, tick) end
return "storm " .. mode .. ": " .. n .. " a frame at " .. at
