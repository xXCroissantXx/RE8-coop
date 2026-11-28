-- item_types.lua (dev only, read-only): methods and fields of the item placement type, and item-category helpers.
local out = {}
local function dump(name, pat)
    local td = sdk.find_type_definition(name)
    if not td then out[#out + 1] = name .. ": none" return end
    local t = td
    while t do
        for _, m in ipairs(t:get_methods()) do
            local n = m:get_name()
            if not pat or n:lower():find(pat) then out[#out + 1] = t:get_full_name() .. "." .. n .. "(" .. m:get_num_params() .. ") -> " .. (m:get_return_type() and m:get_return_type():get_full_name() or "?") end
        end
        for _, f in ipairs(t:get_fields()) do
            local n = f:get_name()
            if not pat or n:lower():find(pat) then out[#out + 1] = t:get_full_name() .. " field " .. n .. " : " .. f:get_type():get_full_name() end
        end
        t = t:get_parent_type()
        if t and t:get_full_name():find("^via%.Component") then break end
    end
end
dump("app.Spawn.ItemSpawnInfo")
for _, n in ipairs({ "app.ItemManager", "app.InventoryManager", "app.ItemDataManager", "app.ItemUtil", "app.ItemDefine" }) do
    dump(n, "categ")
    dump(n, "key")
end
return table.concat(out, "\n")
