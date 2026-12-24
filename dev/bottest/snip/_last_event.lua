-- _last_event.lua (dev only): what event runs in this game: the manager's running handles, each GameEventActionController that is in one, our player's task
local o = {}
local function f(x, n) local ok, v = pcall(x.get_field, x, n) if ok then return v end end
local function c(x, n, ...) local ok, v = pcall(x.call, x, n, ...) return ok and v or nil end
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
for _, gm in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.GameEventManager")))) do
if c(gm, "isRunningEvent(System.Boolean)", false) then
o[#o + 1] = "manager " .. tostring(c(c(gm, "get_GameObject"), "get_Name")) .. " player " .. tostring(c(gm, "getRunningPlayerEvent")) .. " grapple " .. tostring(f(gm, "isGrappleEvent"))
for _, n in ipairs({ "_RunningEventHandleList", "_RunningEventWorkList" }) do
    local l = f(gm, n)
    for i = 0, (l and c(l, "get_Count") or 0) - 1 do
        local h, r = c(l, "get_Item", i), {}
        for _, d in ipairs(h:get_type_definition():get_fields()) do if not d:is_static() then
            local ok, v = pcall(d.get_data, d, h)
            if type(v) == "userdata" then local ok2, s = pcall(function() return v:call("get_Name") end) v = ok2 and s or (pcall(function() s = v:get_type_definition():get_name() end) and s) or "obj" end
            r[#r + 1] = d:get_name() .. "=" .. tostring(v)
        end end
        o[#o + 1] = n .. " " .. table.concat(r, ",")
    end
end
end end
for _, g in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.GameEventActionController")))) do
    local t = c(g, "getCurrentTask")
    if t then
        local go = c(g, "get_GameObject")
        o[#o + 1] = "in one: " .. tostring(c(go, "get_Name")) .. " " .. t:get_type_definition():get_full_name() .. " end=" .. tostring(c(g, "isActionEnd")) .. " status=" .. tostring(f(g, "_Status"))
            .. " play=" .. tostring(c(g, "isPlay")) .. " timeline=" .. tostring(c(g, "isGameEventActionTimeLine")) .. " evend=" .. tostring(c(g, "isEventEnd"))
    end
end
return table.concat(o, string.char(10))
