-- _elv.lua (dev only): House Beneviento's lift, all of it: its status, every logic and motion tree near its shaft, its buttons' prompts, our player's place
local o = {} local s = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local me = B.player():call("get_Transform"):call("get_Position") o[1] = string.format("me %.2f,%.2f,%.2f", me.x, me.y, me.z)
local function each(tn, f) for _, c in ipairs(coop8_elements(s:call("findComponents(System.Type)", sdk.typeof(tn))) or {}) do pcall(function() local g = c:call("get_GameObject") local p = g:call("get_Transform"):call("get_Position")
    if math.abs(p.x + 282.5) < 3 and math.abs(p.z + 3.3) < 3 then f(c, g, p) end end) end end
local function par(g) local r = g:call("get_Transform"):call("get_Parent") return g:call("get_Name") .. (r and "<" .. r:call("get_GameObject"):call("get_Name") or "") end
each("via.behaviortree.BehaviorTree", function(c, g, p) local r = {} for i = 0, c:call("getTreeCount") - 1 do r[#r + 1] = tostring(c:call("getCurrentNodeName", i)) end o[#o + 1] = string.format("T %s y%.1f %s on=%s", par(g), p.y, table.concat(r, "/"), tostring(g:call("get_Update"))) end)
each("via.motion.MotionFsm2", function(c, g, p) o[#o + 1] = string.format("M %s y%.1f %s", par(g), p.y, tostring(c:call("getCurrentNodeName", 0))) end)
each("app.PropsConfigure", function(c, g) local st = c:call("get_status") o[#o + 1] = "P " .. par(g) .. " prog=" .. tostring(st:get_field("GimmickProgress")) .. " ok=" .. tostring(st:get_field("GimmickSuccess")) end)
for _, k in ipairs({ "app.InteractNormal", "app.InteractNormal_UpDown" }) do if sdk.find_type_definition(k) then each(k, function(c, g, p) o[#o + 1] = string.format("I %s y%.1f upd=%s draw=%s", par(g), p.y, tostring(g:call("get_Update")), tostring(g:call("get_Draw"))) end) end end
table.sort(o) return table.concat(o, "\n")
