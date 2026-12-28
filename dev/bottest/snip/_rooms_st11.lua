local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
local out, n = {}, 0
local function walk(f, d)
    while f and n < 6000 do
        n = n + 1
        local name = tostring(f:call('get_Name'))
        if name:find('^st11_%d+_') and not name:find('[Ll]ight') then out[#out + 1] = name .. (f:call('get_Active') and '*' or '') end
        local ch = f:call('get_Child') if ch and d < 9 then walk(ch, d + 1) end
        f = f:call('get_Next')
    end
end
walk(sc:call('get_FirstFolder'), 0)
return n .. ' ' .. table.concat(out, ' ')
