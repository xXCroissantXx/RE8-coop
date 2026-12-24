-- env_state.lua (dev only): is this game loading its rooms as the player moves (app.EnvSceneManager), which room it thinks we are in, is that room here
local em = sdk.get_managed_singleton("app.EnvSceneManager")
if not em then return "no EnvSceneManager" end
local function f(n) local ok, v = pcall(em.get_field, em, n) return ok and tostring(v) or "?" end
local m = B.player():call("get_Transform"):call("get_Position")
return string.format("room=%s cannot=%s override=%s step=%s me %.1f,%.1f,%.1f", f("CurrentRoom"), f("<CannotUpdate>k__BackingField"), f("OverrideCurrentRoom"), f("SceneActivateStep"), m.x, m.y, m.z)
