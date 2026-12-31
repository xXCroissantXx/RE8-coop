-- _doll_take.lua (dev only): our player takes the doll DT_DOLL ("Doll01") out of the puzzle DT_PUZ, by its own prompt (the game's OnSuccessInteract)
local sc=sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'),sdk.find_type_definition('via.SceneManager'),'get_CurrentScene')
for _,c in ipairs(coop8_elements(sc:call('findComponents(System.Type)',sdk.typeof('app.InteractNormal')))) do local go=c:call('get_GameObject') local t,p=go:call('get_Transform'),'' local q=t:call('get_Parent') while q do p=p..'<'..q:call('get_GameObject'):call('get_Name') q=q:call('get_Parent') end
 if p:find('<'..DT_DOLL..'<') and p:find(DT_PUZ) then c:call('OnSuccessInteract',B.player()) return 'took '..p:sub(1,80)..' on='..tostring(c:call('get_Enabled')) end end return 'no such doll'
