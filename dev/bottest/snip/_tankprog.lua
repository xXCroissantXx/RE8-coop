-- _tankprog.lua (dev only): the lycans' tank: its health, its count of hits, broken; and the story's step
local o = {} local s = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
for _, c in ipairs(coop8_elements(s:call("findComponents(System.Type)", sdk.typeof("app.PropsConfigure"))) or {}) do local ok, err = pcall(function()
    local go = c:call("get_GameObject") local n = go:call("get_Name") if not n:find("^sm84_168_Tank") then return end
    local st = c:call("get_status") local r = n .. " prog=" .. tostring(st:get_field("GimmickProgress")) .. " broken=" .. tostring(st:get_field("Broken"))
    if n == "sm84_168_Tank_00_Break" then for _, k in ipairs(coop8_elements(go:call("get_Components"))) do local t = k:get_type_definition():get_full_name()
        if t:find("DamageController") then for _, m in ipairs({ "get_health", "get_maxHealth", "get_isDead" }) do pcall(function() r = r .. " " .. m:sub(5) .. "=" .. tostring(k:call(m)) end) end end end
        r = r .. " node=" .. tostring(go:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree")):call("getCurrentNodeName", 0)) end
    o[#o + 1] = r .. " draw=" .. tostring(go:call("get_Draw")) end) if not ok then o[#o + 1] = "ERR " .. tostring(err) end end
for _, c in ipairs(coop8_elements(s:call("findComponents(System.Type)", sdk.typeof("app.DamageController"))) or {}) do pcall(function()
    local g = c:call("get_GameObject") local p = g:call("get_Transform"):call("get_Position") if math.abs(p.x + 5) > 14 or math.abs(p.z - 97.5) > 14 then return end
    local par = g:call("get_Transform"):call("get_Parent")
    o[#o + 1] = "DC " .. g:call("get_Name") .. "<" .. (par and par:call("get_GameObject"):call("get_Name") or "") .. string.format(" %.1f,%.1f,%.1f hp=%s/%s dead=%s", p.x, p.y, p.z, tostring(c:call("get_health")), tostring(c:call("get_maxHealth")), tostring(c:call("get_isDead"))) end) end
return "step " .. tostring(coop8_story_flows()["c03_1_Main"]) .. " | " .. table.concat(o, " | ")
