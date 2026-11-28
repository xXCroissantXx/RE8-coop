-- Is the game updating? Sample the player's layer-0 animation frame now and 1 s later (bot.tick), plus
-- via.Application's frame count and the game's pause state if exposed.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local p = sdk.get_managed_singleton("app.PropsManager")
local go = p and p:get_field("<Player>k__BackingField")
local mo = go and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
local l0 = mo and safe(mo.call, mo, "getLayer", 0)
local app = sdk.get_native_singleton("via.Application")
local apptd = sdk.find_type_definition("via.Application")
local fc = app and safe(sdk.call_native_func, app, apptd, "get_FrameCount")
local ut = app and safe(sdk.call_native_func, app, apptd, "get_UpTimeSecond")
local now = { frame = l0 and safe(l0.call, l0, "get_Frame"), id = l0 and safe(l0.call, l0, "get_MotionID"), fc = fc, ut = ut, t = os.clock() }
local prev = bot.tick
bot.tick = now
local pm = sdk.get_managed_singleton("app.PauseManager") or sdk.get_managed_singleton("app.GamePauseManager")
local s = string.format("anim frame=%s clip=%s app frames=%s uptime=%s pauseMgr=%s", tostring(now.frame), tostring(now.id), tostring(fc), tostring(ut), tostring(pm ~= nil))
if prev then s = s .. string.format(" | %.1f s later: anim d=%s app frames d=%s", now.t - prev.t,
    tostring(now.frame and prev.frame and now.frame - prev.frame), tostring(now.fc and prev.fc and now.fc - prev.fc)) end
return s
