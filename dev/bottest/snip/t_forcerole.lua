-- t_forcerole.lua (bot test, plan Task 4): a session's roles win over "who played alone longer". With the role forced
-- to "host", the friend's hello leaves this game the host even though the friend played alone far longer; forced to
-- "joiner", it joins even though this game played alone longer; with no forced role the old pick stands. A joiner may
-- send "lobbystart". The join state is put back. Any copy. Prints "TFR PASS" or "TFR FAIL: ...".
local J = coop8_join_state
if type(coop8_join_force) ~= "function" or type(coop8_join_forced) ~= "function" then return "TFR FAIL: coop8_join_force missing" end
local keep = {}
for _, k in ipairs({ "role", "phase", "alone", "t", "host_chapter", "host_flows", "rounds", "ask_t", "forced" }) do keep[k] = J[k] end
local bad = {}
local ok, err = pcall(function()
    J.role, J.phase, J.alone = nil, nil, 10
    coop8_join_force("host")
    coop8_join_on_hello(500)                      -- the friend played alone 500 s, we 10 s
    if J.role ~= "host" then bad[#bad + 1] = "forced host -> role " .. tostring(J.role) end
    J.role, J.phase, J.alone = nil, nil, 500
    coop8_join_force("joiner")
    coop8_join_on_hello(10)                       -- we played alone longer
    if J.role ~= "joiner" or J.phase ~= "wait_chapter" then bad[#bad + 1] = "forced joiner -> " .. tostring(J.role) .. "/" .. tostring(J.phase) end
    if coop8_join_forced() ~= "joiner" then bad[#bad + 1] = "coop8_join_forced() " .. tostring(coop8_join_forced()) end
    if not coop8_join_allows("lobbystart new 1 5") then bad[#bad + 1] = "a joiner can't send lobbystart" end
    coop8_join_force(nil)
    J.role, J.phase, J.alone = nil, nil, 10
    coop8_join_on_hello(500)                      -- not forced: the old pick (we are the newcomer)
    if J.role ~= "joiner" then bad[#bad + 1] = "not forced -> role " .. tostring(J.role) .. " (want joiner)" end
end)
for k, v in pairs(keep) do J[k] = v end
if not ok then return "TFR FAIL: error " .. tostring(err) end
return #bad == 0 and "TFR PASS" or ("TFR FAIL: " .. table.concat(bad, "; "))
