-- lyc_pool.lua (dev): switch on the village's lycan pool folder (em1240Pool), so lycans can be brought out from a save
-- made after the barn fight
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local hit
local function walk(f, depth)
  while f and not hit do
    if f:call('get_Name') == 'em1240Pool' then hit = f return end
    local ok, ch = pcall(f.call, f, 'get_Child')
    if ok and ch and depth < 8 then walk(ch, depth + 1) end
    local ok2, nx = pcall(f.call, f, 'get_Next')
    f = ok2 and nx or nil
  end
end
walk(sc:call('get_FirstFolder'), 0)
if not hit then return 'no em1240Pool folder' end
if hit:call('get_Active') == true then return 'already on' end
return 'activate ' .. tostring(pcall(hit.call, hit, 'activate'))
