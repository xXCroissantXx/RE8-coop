-- the castle's cold zones: each with the prop that lets the cold in, is it broken here, who stands in it
local out = {}
local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
for _, c in ipairs(coop8_elements(sc:call('findComponents(System.Type)', sdk.typeof('app.WitchColdArea'))) or {}) do
    local ok, e = pcall(function()
        local go = c:call('get_GameObject') local q = go:call('get_Transform'):call('get_Position')
        local pc, st = c:get_field('PropsConfigure'), c:get_field('PropsStatus')
        local pn, pp = 'nil', nil
        if pc then local g = pc:call('get_GameObject') pn = g:call('get_Name') pp = g:call('get_Transform'):call('get_Position') end
        local w = c:get_field('InWitchOrderList')
        out[#out + 1] = string.format('%s @%.1f,%.1f,%.1f mark=%s prop=%s%s broken=%s witches=%s player=%s', go:call('get_Name'), q.x, q.y, q.z, tostring(c:get_field('IsBreakMark')), pn,
            pp and string.format('@%.1f,%.1f,%.1f', pp.x, pp.y, pp.z) or '', tostring(st and st:get_field('Broken')), tostring(w and w:call('get_Count')), tostring(c:get_field('Player') ~= nil))
    end)
    if not ok then out[#out + 1] = 'err ' .. tostring(e) end
end
return #out .. string.char(10) .. table.concat(out, string.char(10))
