-- While SceneTransitionManager waits at MainLoopNo 12 for endLoadData_, issue the autosave read ourselves.
local H = sdk.find_type_definition("app.SaveLoadHelper")
local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
local before = string.format("before: MainLoopNo=%s endLoadData_=%s IsNowLoad=%s", tostring(stm:get_field("MainLoopNo")),
    tostring(stm:get_field("endLoadData_")), tostring(H:get_method("IsNowLoad"):call(nil)))
local ok, h = pcall(function() return H:get_method("StartLoadAuto(System.Object)"):call(nil, nil) end)
return before .. " | StartLoadAuto ok=" .. tostring(ok) .. " handle=" .. tostring(h) .. " IsNowLoad=" .. tostring(H:get_method("IsNowLoad"):call(nil))