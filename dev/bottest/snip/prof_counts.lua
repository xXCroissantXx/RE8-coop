local app = sdk.get_native_singleton("via.Application")
local td = sdk.find_type_definition("via.Application")
local fc = app and sdk.call_native_func(app, td, "get_FrameCount")
local dt = app and sdk.call_native_func(app, td, "get_DeltaTime")
return string.format("gameframe=%s delta=%s frames=%s join=%s dev=%s clock=%.3f", tostring(fc), tostring(dt), tostring(PROF.frames),
    tostring(PROF.n["coop8_join frame"]), tostring(PROF.n["coop8_dev frame"]), os.clock())
