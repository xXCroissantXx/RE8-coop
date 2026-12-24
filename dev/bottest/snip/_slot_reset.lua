-- _slot_reset.lua (dev only): the item slots whose name fits SLOT_ON as never used: what they count back to 0, the mod's memory of them gone
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local o, G = {}, coop8_gimmicks
for _, p in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.ItemUseCheckParam")))) do pcall(function()
    local g = p:call("get_GameObject") if not g:call("get_Name"):find(SLOT_ON) then return end
    local pc = g:call("getComponent(System.Type)", sdk.typeof("app.PropsConfigure"))
    if pc then o[#o + 1] = tostring(pcall(function() pc:call("get_order"):call("PropsSetProgressGimmick", 0) end)) end
end) end
for _, t in ipairs({ G.muted, G.flips, G.slot_fin, G.slot_used, G.slot_applying, G.slotend_pending, G.slot_pending, G.slot_state }) do for k in pairs(t) do if tostring(k):find(SLOT_ON:gsub("%^", "")) then t[k] = nil end end end
return table.concat(o, " ")
