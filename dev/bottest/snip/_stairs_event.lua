-- _stairs_event.lua (dev only): what the friend's game sends as the stairs break under them: our player must stay where they are, with no scene here
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene") local o = {}
local function pos() local p = B.player():call("get_Transform"):call("get_Position") return string.format("%.1f %.1f %.1f", p.x, p.y, p.z) end
for _, c in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree")))) do pcall(function() local go = c:call("get_GameObject") if go:call("get_Name") ~= "sm83_327_BreakStairs_00_Break" then return end
    local p = go:call("get_Transform"):call("get_Position") local id = string.format("%s@%.1f,%.1f,%.1f", go:call("get_Name"), p.x, p.y, p.z)
    local a = {} for _, nd in ipairs(c:get_tree(0):get_tree_object():get_nodes()) do local t = {} for _, x in ipairs(nd:get_actions() or {}) do t[#t + 1] = x:get_type_definition():get_name() end a[#a + 1] = tostring(nd:get_name()) .. "[" .. table.concat(t, ",") .. "]" end
    o[#o + 1] = id .. " at " .. tostring(c:call("getCurrentNodeName", 0)) .. " " .. table.concat(a, " ") if SE_GO then for _, h in ipairs(coop8_event_handlers) do pcall(h, "fsm " .. id .. " InteractEvent") pcall(h, "fsm " .. id .. "#P InteractEvent") end end end) end
return pos() .. " ev " .. tostring(coop8_event_running(os.clock())) .. "\n" .. table.concat(o, "\n")
