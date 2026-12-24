-- _ride.lua (dev only): our player's ride state and the mech: riding, saved, health, places
local p = B.player() local cfg = p:call("getComponent(System.Type)", sdk.typeof("app.PlayerConfigure")) local rc = cfg:call("getReferenceContainer") local st = nil
for _, n in ipairs({ "get_characterStatus", "get_characterCore", "get_characterOrder" }) do local ok, x = pcall(rc.call, rc, n) if ok and x and pcall(x.call, x, "get_isRideCannonRoader") then local ok2, v = pcall(x.call, x, "get_isRideCannonRoader") if ok2 and v ~= nil then st = x break end end end
local o = {}
local function at(g) local q = g:call("get_Transform"):call("get_Position") return string.format("%.1f,%.1f,%.1f", q.x, q.y, q.z) end
o[1] = "ride=" .. tostring(st and st:call("get_isRideCannonRoader")) .. " via=" .. tostring(st and st:get_type_definition():get_name()) .. " player@" .. at(p) .. " draw=" .. tostring(p:call("get_Draw"))
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
for _, m in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.CannonRoaderConfigure"))) or {}) do local g = m:call("get_GameObject")
    local hp = "?" pcall(function() local d = m:call("getReferenceContainer"):call("get_damageController") hp = tostring(d:call("get_currentHealth")) end)
    o[#o + 1] = "mech " .. g:call("get_Name") .. "@" .. at(g) .. " draw=" .. tostring(g:call("get_Draw")) .. " upd=" .. tostring(g:call("get_Update")) .. " hp=" .. hp end
return table.concat(o, " | ")
