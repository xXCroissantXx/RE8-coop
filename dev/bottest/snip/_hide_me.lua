-- _hide_me.lua (dev only): how our player hides now, by the game's own marks; HIDE_PRESS = "bed1" | "bed2" | "locker" (its door from outside), "close" and "out" (from inside): our player presses that prompt
local function s(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local pl, o = B.player(), {}
local me = pl:call("get_Transform"):call("get_Position")
if HIDE_PRESS then
    local want, best, bd = HIDE_PRESS, nil, 1e9
    for _, c in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.InteractNormal")))) do pcall(function()
        local g = c:call("get_GameObject") local n, t = g:call("get_Name"), g:call("get_Transform") local q = t:call("get_Position")
        local par = t:call("get_Parent") par = par and par:call("get_GameObject"):call("get_Name") or ""
        local fit = want == "bed1" and par:find("creeping_01") or want == "bed2" and par:find("creeping_02") or want == "locker" and n == "InteractNormal_OpenOut" and par:find("Locker") or want == "close" and n == "InteractNormal_Close" and par:find("Locker") or want == "out" and n == "InteractNormal_OpenIn" and par:find("Locker")
        local d = (q.x - me.x) ^ 2 + (q.y - me.y) ^ 2 + (q.z - me.z) ^ 2
        if fit and d < bd then best, bd = c, d end end) end
    o[#o + 1] = "press " .. want .. " " .. tostring(best and pcall(best.call, best, "OnSuccessInteract", pl)) .. string.format(" %.1fm", bd ^ 0.5)
    HIDE_PRESS = nil
end
for _, bt in ipairs(coop8_elements(pl:call("get_Components"))) do local n = bt:get_type_definition():get_full_name()
    if n:find("ehaviorTree") or n:find("Fsm") then o[#o + 1] = n:match("[^.]+$") .. "=" .. tostring(s(bt.call, bt, "getCurrentNodeName", 0)) end
    local st = n:find("PlayerUpdater") and s(bt.call, bt, "get_playerstatus")
    if st then for _, k in ipairs({ "isHideShelf", "isInLocker", "isCrouch", "isPlayerNoneOperatable", "isProne", "isDead", "isGrappled" }) do local v = s(st.call, st, "get_" .. k) if v == nil then v = s(st.get_field, st, "<" .. k .. ">k__BackingField") end if v ~= nil then o[#o + 1] = k .. "=" .. tostring(v) end end end end
for _, bt in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree")))) do pcall(function()
    local n = bt:call("get_GameObject"):call("get_Name")
    if n:find("^PlayerHideArea") or n:find("^LockerCheck") or n:find("^BedCheck") or n:find("^OfficeCheck") or n:find("^RansackRoomArea") or n:find("^BedRoomArea") or n:find("^Bedroom_Sensor") then local v = tostring(s(bt.call, bt, "getCurrentNodeName", 0)) if v ~= "" then o[#o + 1] = n .. ":" .. v end end end) end
o[#o + 1] = string.format("at %.1f,%.1f,%.1f", me.x, me.y, me.z)
return table.concat(o, " | ")
