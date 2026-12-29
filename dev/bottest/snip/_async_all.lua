-- _async_all.lua (dev only): every folder controller the game's own folder manager knows here is asked to load. The game may get heavy: a throw-away session
local m = sdk.get_managed_singleton("app.AsyncFolderControlManager")
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local cs = coop8_elements(scene:call("findComponents(System.Type)", sdk.typeof("app.AsyncFolderController")))
local o = { #cs .. " controllers" }
if ALL_GO then o[#o + 1] = "all: " .. tostring(pcall(m.call, m, "requestActivateAll")) ALL_GO = nil end
for i = 1, math.min(#cs, ALL_LIST or 0) do local f = {} for _, x in ipairs(cs[i]:get_type_definition():get_fields()) do local ok, v = pcall(x.get_data, x, cs[i]) if ok and not x:is_static() then f[#f + 1] = x:get_name() .. "=" .. tostring(type(v) == "userdata" and (pcall(v.call, v, "get_Path") and v:call("get_Path")) or v) end end
    o[#o + 1] = cs[i]:call("get_GameObject"):call("get_Name") .. " " .. table.concat(f, " ") end
return table.concat(o, "\n")
