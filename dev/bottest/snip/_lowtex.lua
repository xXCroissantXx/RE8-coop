-- _lowtex.lua (dev): this game's textures at their lowest (0.9 GB of graphics memory less each: four games on a 16 GB card)
local rc = sdk.call_native_func(sdk.get_native_singleton("via.render.Renderer"), sdk.find_type_definition("via.render.Renderer"), "get_RenderConfig")
rc:call("set_TextureQuality", 0)
return "textures low"
