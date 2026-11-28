-- Where is the player, which folder, third-person mesh?, loading?, transition step.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local p = sdk.get_managed_singleton("app.PropsManager")
local go = p and p:get_field("<Player>k__BackingField")
local H = sdk.find_type_definition("app.SaveLoadHelper")
local busy = safe(function() return H:get_method("IsNowLoad"):call(nil) end)
if not go then return "no player; IsNowLoad=" .. tostring(busy) end
local v = go:call("get_Transform"):call("get_Position")
local f = go:call("get_Folder")
local m = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
local mesh = m and safe(function() return m:call("getMesh"):call("get_ResourcePath") end)
return string.format("%s pos=%.2f %.2f %.2f folder=%s mesh=%s IsNowLoad=%s", go:call("get_Name"), v.x, v.y, v.z,
    tostring(f and safe(f.call, f, "get_Path")), tostring(mesh), tostring(busy))
