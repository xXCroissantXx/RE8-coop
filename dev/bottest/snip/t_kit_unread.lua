-- t_kit_unread.lua (dev test, review 2026-12-21): a record of our things that is there but can't be read right now
-- isn't taken as an empty one (it was, and the next look wrote over it), and a bag that can't be read is no record of
-- "no Lei, no weapons". Pure, but for the look on the disk for our own record.
local read, snap, disk = coop8_kit_read, coop8_kit_snapshot, coop8_kit_on_disk
if not (read and snap and disk) then return "FAIL coop8_kit_read / snapshot / on_disk missing" end
local out, bad = {}, 0
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = (got == want and "ok   " or "BAD  ") .. what .. ": " .. tostring(got) .. " (want " .. tostring(want) .. ")"
end
local text = coop8_kit_serialize({ [0] = { money = 77, weapons = {} } })
local yes, no = function() return true end, function() return false end
check("a record that reads", read("own", function() return text end, yes)[0].money, 77)
check("no record yet: an empty one", next(read("own", function() return nil end, no) or { bad = 1 }), nil)
check("there, but it can't be read: none", read("own", function() return nil end, yes), nil)
check("there, but it reads as nothing: none", read("own", function() return "" end, yes), nil)
check("a save in doubt: an empty one", next(read("none", function() error("not asked") end, yes)), nil)
check("our own record is found on the disk", disk(coop8_kit_own_file()), true)
check("a slot's record that isn't there", disk("coop8_kit_slot987.txt"), false)
check("a bag that can't be read", snap({ call = function() error("gone") end }), nil)
return (bad == 0 and "PASS " or "FAIL ") .. (#out - bad) .. "/" .. #out .. string.char(10) .. table.concat(out, string.char(10))
