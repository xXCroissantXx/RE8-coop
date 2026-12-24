-- t_own_items_rules.lua (dev test, owner 2026-12-23: "I don't think supplies and items dropped by enemies should be shared amongst players"):
-- supplies are each your own from the start, an old settings file's default included; and a guest who loads the host's world keeps what
-- they had and hadn't picked up themselves.
local bad = {}
local function want(what, got, w) if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " not " .. tostring(w) end end
local S = coop8_menu_settings_from
if not S then bad[#bad + 1] = "coop8_menu_settings_from missing" else
    want("no file", S(nil).own_supplies, true)
    want("a file of an older version", S({ shared_supplies = true, messages = false }).own_supplies, true)
    want("its other settings stay", S({ shared_supplies = true, messages = false }).messages, false)
    want("chosen in this version", S({ own_supplies = false }).own_supplies, false)
    want("a wrong type", S({ own_supplies = "x" }).own_supplies, true)
end
local K = coop8_items_own_kind
if not K then bad[#bad + 1] = "coop8_items_own_kind missing" else
    for _, sh in ipairs({ true, false }) do
        local t = sh and " (shared supplies)" or " (own supplies)"
        want("a key item" .. t, K(6, false, sh), false)
        want("Rose's flask" .. t, K(6, true, sh), true)
        for _, c in ipairs({ 1, 3, 5, 7, 8, 12 }) do want("category " .. c .. t, K(c, false, sh), true) end
        want("ammo" .. t, K(2, false, sh), not sh)
        want("unknown" .. t, K(nil, false, sh), false)
    end
end
local R = coop8_hostworld_item
if not R then bad[#bad + 1] = "coop8_hostworld_item missing" else
    want("key item the host has", R(false, false, true), "host")
    want("key item only we have", R(false, true, false), "host")
    want("both picked theirs", R(true, true, true), "host")
    want("neither", R(true, false, false), "host")
    want("only the host picked it", R(true, false, true), "mine")
    want("only the host, and we were never there", R(true, nil, true), "new")
    want("only we picked it", R(true, true, false), "mine")
    want("we were never there, nobody took it", R(true, nil, false), "host")
end
return #bad == 0 and "PASS all" or ("FAIL " .. table.concat(bad, "; "))
