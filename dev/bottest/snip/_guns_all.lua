-- _guns_all.lua (dev only, this copy's bag in memory): every weapon name of the game put in the bag for 0.1 s, one after the other, and out again. GA.out: which exist and their mesh.
GA = { names = {}, out = {}, k = 0, t = 0 }
for _, f in ipairs(sdk.find_type_definition("app.ObjectNames"):get_fields()) do local n = f:get_name() if n:find("^ri3%d%d%d$") then GA.names[#GA.names + 1] = { n, f:get_data(nil) } end end
local im = sdk.get_managed_singleton("app.InventoryManager")
local function find(id)
    local items = im:call("get_activeInventory"):call("get_items")
    for i = 0, items:call("get_Count") - 1 do local it = items:call("get_Item", i) local w = it:call("get_work") if w and w:get_field("ItemID") == id then return it, w end end
end
coop8_bag_jobs.guns_in = function()
    if GA.done or os.clock() - GA.t < 0.1 then return end
    GA.t = os.clock()
    if not GA.big then GA.big = true for _ = 1, 4 do pcall(im.call, im:call("get_activeInventory"), "addExtendLevel") end return end      -- (a long gun needs the room)
    if GA.cur then
        local it, w = find(GA.cur[2])
        if it then
            local ok, p = pcall(function() local go = it:get_field("<owner>k__BackingField") return go:call("getComponent(System.Type)", sdk.typeof("via.render.Mesh")):call("getMesh"):call("get_ResourcePath") end)
            GA.out[#GA.out + 1] = GA.cur[1] .. " " .. it:get_type_definition():get_name() .. " " .. tostring(ok and p):gsub(".*/", "")
            if not GA.had then im:call("get_activeInventory"):call("removeItem", w, false) end
        end
        GA.cur = nil
        return
    end
    GA.k = GA.k + 1
    GA.cur = GA.names[GA.k]
    if not GA.cur then GA.done = true return end
    GA.had = find(GA.cur[2]) ~= nil
    if not GA.had then im:call("createAndAddItem", GA.cur[2], 1, 0, 0) end
end
return #GA.names .. " names"
