-- (dev only) the castle's daughters: spawn points and what they wait for, and the library fight's zones near us
local out = {} local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
local me = B.player():call('get_Transform'):call('get_Position')
for _, c in ipairs(coop8_elements(sc:call('findComponents(System.Type)', sdk.typeof('via.behaviortree.BehaviorTree'))) or {}) do
    local ok, e = pcall(function() local g = c:call('get_GameObject') local n = g:call('get_Name')
        if n:find('LibraryBattle') or n:find('LibraryB') then out[#out+1] = 'tree ' .. n .. ' draw=' .. tostring(g:call('get_DrawSelf')) .. ' enabled=' .. tostring(c:call('get_Enabled')) end end)
end
local tr = sc:call('get_FirstTransform') local k = 0
while tr and k < 60000 do k = k + 1
    local ok, e = pcall(function() local g = tr:call('get_GameObject') local n = g:call('get_Name')
        local f = g:call('get_Folder') local p = f and f:call('get_Path') or ''
        if p:find('Library') and (n:find('em126') or n:find('Spawn') or n:find('Trigger') or n:find('Zone') or n:find('Event')) then local q = tr:call('get_Position')
            out[#out+1] = string.format('%s [%s] @%.1f,%.1f,%.1f upd=%s d=%.1f', n, p:match('[^/]*/[^/]*$') or p, q.x, q.y, q.z, tostring(g:call('get_UpdateSelf')), math.sqrt((q.x-me.x)^2+(q.z-me.z)^2)) end end)
    tr = tr:call('get_Next')
end
return string.format('me %.1f,%.1f,%.1f  %d transforms', me.x, me.y, me.z, k) .. string.char(10) .. table.concat(out, string.char(10))
