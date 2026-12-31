-- _pause_hold.lua (dev only): PAUSE_HOLD = true: this game counts as paused all the time (the bag's / a note's pause), whatever lets it go.
-- And a record of every enemy's spawn point meanwhile: PHOLD[name] = { waited = longest stay in SpawnWait, off = longest time out but switched
-- off, out = came out }. PHOLD_SAY() -> "n asked out|name waited 4.2 off 0.0;..." (those over 3 s). Which: app.Spawn.SpawnInfo (all bosses too).
PHOLD, PHOLD_LOG = {}, {}
function PHOLD_SAY()
    local n, late, names = 0, {}, {}
    for k, r in pairs(PHOLD) do
        if r.out then n = n + 1 names[#names + 1] = k end
        if r.waited > 3 or r.off > 3 then late[#late + 1] = string.format("%s waited %.1f off %.1f", k, r.waited, r.off) end
    end
    table.sort(names) table.sort(late)
    return n .. "|" .. table.concat(late, "; ") .. "|" .. table.concat(names, " ")
end
if not PHOLD_HOOKED then
    PHOLD_HOOKED = true
    local names = {}
    for _, f in ipairs(sdk.find_type_definition("app.Spawn.SpawnStateName"):get_fields()) do
        pcall(function() if f:get_name():find("Hash$") then names[f:get_data(nil)] = f:get_name():gsub("Hash$", "") end end)
    end
    PHOLD_NAMES = names
    local px = sdk.find_type_definition("app.PauseProxy")
    local req, typ = px:get_method("requestPause"), sdk.find_type_definition("app.PauseType"):get_field("InGamePartial"):get_data(nil)
    local list, t_list, t_look = {}, 0, 0
    re.on_pre_application_entry("UpdateBehavior", function()
        local ok, e = pcall(function()
            if PAUSE_HOLD and coop8_in_play() == true then req:call(nil, typ) end
            local now = os.clock()
            if now - t_look < 0.2 then return end
            local dt = now - t_look t_look = now
            if dt > 1 then return end                                                    -- (a load, a hitch: not counted)
            if now - t_list > 2 then t_list, list = now, {}
                local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
                for _, c in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.Spawn.EnemySpawnInfo"))) or {}) do
                    local g = c:call("get_GameObject") list[#list + 1] = { c = c, n = g:call("get_Name") .. "@" .. string.format("%x", g:get_address() & 0xffff) }
                end
            end
            for _, s in ipairs(list) do pcall(function()
                if s.c:call("get_Valid") == false then return end
                local st, i = names[s.c:get_field("CurrentStateHash")], s.c:get_field("SpawnInstance")
                local up = i and i:call("get_Update") == true
                local r = PHOLD[s.n]
                if not r then if st ~= "SpawnWait" and not up then return end r = { waited = 0, off = 0, w = 0, o = 0 } PHOLD[s.n] = r end
                r.w = st == "SpawnWait" and r.w + dt or 0
                r.o = (s.c:call("get_isSpawned") == true and i and not up and s.c:get_field("IsSleep") ~= true) and r.o + dt or 0
                r.waited, r.off = math.max(r.waited, r.w), math.max(r.off, r.o)
                if up then r.out = true end
                local w = string.format("%s spawned %s body %s on %s sleep %s", tostring(st), tostring(s.c:call("get_isSpawned")), tostring(i ~= nil), tostring(up), tostring(s.c:get_field("IsSleep")))
                if w ~= r.last and #PHOLD_LOG < 400 then r.last = w PHOLD_LOG[#PHOLD_LOG + 1] = string.format("%s %s: %s | scene %s", os.date("%H:%M:%S"), s.n, w, tostring(coop8_event_running(now) == true)) end
                r.st = st
            end) end
        end)
        if not ok then PHOLD_ERR = tostring(e) end
    end)
end
return "holding " .. tostring(PAUSE_HOLD) .. " states " .. (function() local n = 0 for _ in pairs(PHOLD_NAMES) do n = n + 1 end return n end)()
