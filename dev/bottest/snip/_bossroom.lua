-- _bossroom.lua (dev only): GOROOM = a room: our game told to load it as the one we are in
sdk.get_managed_singleton("app.EnvSceneManager"):call("requestOverrideCurrentRoom(System.String)", GOROOM) return "asked " .. tostring(GOROOM)
