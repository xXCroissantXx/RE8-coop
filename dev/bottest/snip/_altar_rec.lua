-- _altar_rec.lua (dev only): what the game would save of Rose's altar now: the state hashes in each part's save record
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local o = {}
for k, n in pairs({ Case = "Ch10_PurificationShardCase", A = "sm90_116_MaskA_00", B = "sm90_117_MaskB_00", C = "sm90_118_MaskC_00" }) do
    local g = sc:call("findGameObject(System.String)", n)
    local c = g and g:call("getComponent(System.Type)", sdk.typeof("app.PropsBehaviorTreeSave"))
    local rec = c and c:call("GetSaveSection")
    local list, h = rec and rec:get_field("TreeInfo"), {}
    for i = 0, (list and list:call("get_Count") or 0) - 1 do h[#h + 1] = string.format("%x", list:call("get_Item", i):get_field("StateNameHash")) end
    o[#o + 1] = k .. "=" .. (not g and "gone" or not c and "nosave" or #h == 0 and "none" or table.concat(h, ","))
end
table.sort(o)
return table.concat(o, " ")
