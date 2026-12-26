-- t_tough_menu.lua (dev test): the "Enemy strength" setting: Tougher from the start (owner 2026-12-26; an old file too), a pick kept, Normal > Tougher > Much tougher > Normal,
-- said to coop8_tough.lua, and in a friend's session the host's shows and ours can't be picked.
local bad = {}
local function want(what, got, w) if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " not " .. tostring(w) end end
local S, X = coop8_menu_settings_from, coop8_menu_enemies_item
want("no file", S(nil).enemies, "more")
want("an older file", S({ messages = false }).enemies, "more")
want("Normal picked", S({ enemies = "normal" }).enemies, "normal")
want("kept", S({ enemies = "much" }).enemies, "much")
if not X then bad[#bad + 1] = "coop8_menu_enemies_item missing" return "FAIL " .. table.concat(bad, "; ") end
local function value() local _, v = X.label() return v end
local now, was = coop8_tough_now, coop8_enemy_strength
local on, lead = "normal", true
coop8_tough_now = function() return on, lead end
local seen = {}
for _ = 1, 3 do X.run() seen[#seen + 1] = value() .. "=" .. tostring(coop8_enemy_strength) end
local n = 0
for _, w in ipairs({ "Normal=normal", "Tougher=more", "Much tougher=much" }) do
    for _, g in ipairs(seen) do if g == w then n = n + 1 end end
end
want("three picks go round (" .. table.concat(seen, ", ") .. ")", n, 3)
on, lead = "much", false
local mine = coop8_enemy_strength
want("the host's shows", value(), "Much tougher (host)")
X.run()
want("a guest doesn't pick", coop8_enemy_strength, mine)
coop8_tough_now = now
for _ = 1, 3 do if coop8_enemy_strength ~= was then X.run() end end
want("put back", coop8_enemy_strength, was)
return #bad == 0 and "PASS all" or ("FAIL " .. table.concat(bad, "; "))
