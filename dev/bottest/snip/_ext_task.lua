-- _ext_task.lua (dev only): is an enemy inside an event action (a grab): its EventActionController's tasks. BM_ID: its id
local e = coop8_enemies.tracked[BM_ID or "c02_7_EnemySet_boss/em1310_SpawnInfo"] if not e then return "none" end
local o = {}
local function f(x, n) local ok, v = pcall(x.get_field, x, n) if ok then return v end end
local function c(x, n) local ok, v = pcall(x.call, x, n) return ok and tostring(v) or "err" end
local st = f(e.up:call("get_think"), "CharacterStatus")
for _, n in ipairs({ "get_isSetMotionExternalTask", "get_isInGrappleEvent", "get_isInGrappleEventSelf", "get_isDamage", "get_isDead" }) do o[#o + 1] = n .. "=" .. c(st, n) end
local ec = f(st, "EventActionController")
for _, n in ipairs({ "isActive", "activeTaskID", "canChangeTask" }) do o[#o + 1] = n .. "=" .. c(ec, n) end
o[#o + 1] = "_TaskStatus=" .. tostring(f(ec, "_TaskStatus"))
for _, n in ipairs({ "_CurrentTask", "_NextTask" }) do
    local t = f(ec, n)
    if t then
        local r, ty = {}, t:get_type_definition()
        while ty and ty:get_full_name() ~= "System.Object" do
            for _, d in ipairs(ty:get_fields()) do if not d:is_static() then
                local ok, v = pcall(d.get_data, d, t)
                if type(v) == "userdata" then local ok2, s = pcall(function() return v:call("get_Name") end) v = ok2 and s or "obj" end
                r[#r + 1] = d:get_name() .. "=" .. tostring(v)
            end end
            ty = ty:get_parent_type()
        end
        o[#o + 1] = n .. " " .. t:get_type_definition():get_full_name() .. "{" .. table.concat(r, ",") .. "}"
    else o[#o + 1] = n .. "=nil" end
end
return table.concat(o, string.char(10))
