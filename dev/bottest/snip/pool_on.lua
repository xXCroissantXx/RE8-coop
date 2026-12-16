-- pool_on.lua (dev): the object pools named POOLS (a pattern) switched on, so their enemies can be brought out before the story gets there
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local o = {}
local function walk(f, d)
  while f do
    local n = f:call('get_Name')
    if tostring(n):find(POOLS) then
      if f:call('get_Active') == true then o[#o + 1] = n .. " on already" else o[#o + 1] = n .. " " .. tostring((pcall(f.call, f, 'activate'))) end
    end
    local ok, ch = pcall(f.call, f, 'get_Child') if ok and ch and d < 10 then walk(ch, d + 1) end
    local ok2, nx = pcall(f.call, f, 'get_Next') f = ok2 and nx or nil
  end
end
walk(sc:call('get_FirstFolder'), 0)
return #o > 0 and table.concat(o, ", ") or "no such pool"
