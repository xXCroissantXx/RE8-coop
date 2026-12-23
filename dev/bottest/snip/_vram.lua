-- _vram.lua (dev): graphics memory this game uses; VR_SET = bytes for the texture pool, VR_BIAS = load level bias (four games on one PC)
local out = {}
local n, d = sdk.get_native_singleton("via.render.Renderer"), sdk.find_type_definition("via.render.Renderer")
local rc = sdk.call_native_func(n, d, "get_RenderConfig")
local td = rc:get_type_definition()
for _, m in ipairs(td:get_methods()) do if m:get_name():find("StreamingVRAM") then local p = {} for _, x in ipairs(m:get_param_types()) do p[#p + 1] = x:get_full_name() end out[#out + 1] = m:get_name() .. "(" .. table.concat(p, ",") .. ")->" .. m:get_return_type():get_full_name() end end
local function g() local o = {} for q = 0, 5 do local ok, v = pcall(rc.call, rc, "getStreamingVRAMSize", q) o[#o + 1] = tostring(v) end return table.concat(o, ",") end
out[#out + 1] = "pool " .. g() .. " bias " .. tostring(rc:call("get_StreamingTextureLoadLevelBias")) .. " tq " .. tostring(rc:call("get_TextureQuality"))
if VR_Q then rc:call("set_TextureQuality", VR_Q) end
if VR_SET then for q = 0, 4 do pcall(rc.call, rc, "setStreamingVRAMSize", q, VR_SET) end out[#out + 1] = "now " .. g() end
if VR_BIAS then rc:call("set_StreamingTextureLoadLevelBias", VR_BIAS) end
out[#out + 1] = string.format("used %.2f GB of %.2f", sdk.call_native_func(n, d, "get_UsedVramSize64") / 2 ^ 30, sdk.call_native_func(n, d, "get_VramSize64") / 2 ^ 30)
return table.concat(out, " | ")
