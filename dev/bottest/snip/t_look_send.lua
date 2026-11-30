-- t_look_send.lua (dev test): picking a character (coop8_set_look, what the menus' "Your character" pages call) makes
-- it ours (coop8_my_look), keeps it in the settings file (coop8_menu.json), sends "look <key>" to the friend exactly
-- once within 3 s, and the re-sync (coop8_resync_providers, answered to the friend's hello) carries it. Our pick is
-- put back after.
if not (coop8_set_look and coop8_look_by_key) then return "FAIL: no coop8_set_look" end
local before = coop8_my_look or "ethan"
local pick = before == "heisenberg" and "luiza" or "heisenberg"
local ME = { t0 = os.clock(), sent = {} }
TLS = ME
local orig = coop8_send_event
coop8_send_event = function(t)
    if type(t) == "string" and t:find("^look ") then ME.sent[#ME.sent + 1] = t end
    return orig(t)
end
local entry = coop8_set_look(pick)
ME.mine = coop8_my_look
re.on_frame(function()
    if TLS ~= ME or ME.result then return end
    if os.clock() - ME.t0 < 3.0 then return end
    if coop8_send_event ~= orig then coop8_send_event = orig end
    local raw = fs.read("coop8_menu.json") or ""
    local saved = raw:find('"look"%s*:%s*"' .. pick .. '"') ~= nil
    local rs = {}
    for _, f in ipairs(coop8_resync_providers or {}) do
        local ok, lines = pcall(f)
        if ok and lines then for _, l in ipairs(lines) do if l:find("^look ") then rs[#rs + 1] = l end end end
    end
    local n = 0
    for _, t in ipairs(ME.sent) do if t == "look " .. pick then n = n + 1 end end
    local in_rs = #rs == 1 and rs[1] == "look " .. pick
    coop8_set_look(before)
    local ok = entry ~= nil and entry.key == pick and ME.mine == pick and saved and n == 1 and #ME.sent == 1 and in_rs
    ME.result = (ok and "PASS" or "FAIL") .. string.format(" picked %s: ours=%s, saved=%s, sent %d time(s) (%d look messages), re-sync: %s; put back %s",
        pick, tostring(ME.mine), tostring(saved), n, #ME.sent, table.concat(rs, ", "), before)
end)
return "running 3 s: pick " .. pick
