-- _still.lua (dev only): is this game's world moving? place, pause bits, time, view, what the body hangs on
local o = {} local function add(n, f) local ok, v = pcall(f) o[#o + 1] = n .. "=" .. tostring(v) end
local go = B.player() local t = go:call("get_Transform")
add("pos", function() local p = t:call("get_Position") return string.format("%.2f %.2f %.2f", p.x, p.y, p.z) end)
add("parent", function() local p = t:call("get_Parent") return p and p:call("get_GameObject"):call("get_Name") end)
add("tscale", function() return go:call("get_TimeScale") end)
add("mc", function() local mc = go:call("getComponent(System.Type)", sdk.typeof("app.MoveController")) local f = {} for _, x in ipairs(mc:get_type_definition():get_fields()) do if not x:is_static() then local v = x:get_data(mc) if type(v) ~= "userdata" then f[#f + 1] = x:get_name() .. ":" .. tostring(v) end end end return table.concat(f, ",") end)
add("gscale", function() return sdk.call_native_func(sdk.get_native_singleton("via.Application"), sdk.find_type_definition("via.Application"), "get_GlobalSpeed") end)
add("frame", function() return sdk.call_native_func(sdk.get_native_singleton("via.Application"), sdk.find_type_definition("via.Application"), "get_FrameCount") end)
add("pausebits", function() local m = sdk.get_managed_singleton("app.PauseManager") local f = {} for _, x in ipairs(m:get_type_definition():get_fields()) do local v = x:get_data(m) if type(v) ~= "userdata" then f[#f + 1] = x:get_name() .. ":" .. tostring(v) end end return table.concat(f, ",") end)
add("iconic", function() return tostring(coop8_nopause and coop8_nopause.background) end)
add("role", function() return coop8_join_role() .. " " .. tostring(coop8_current_chapter()) end)
return table.concat(o, " | ")
