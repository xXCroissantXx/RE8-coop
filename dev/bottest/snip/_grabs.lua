-- _grabs.lua (dev only): every GrappleEventController with somebody in it: owner, requester, opponent, is it interruptable, running
local o = {}
local function f(x, n) local ok, v = pcall(x.get_field, x, n) if ok then return v end end
local function nm(g) local ok, n = pcall(g.call, g, "get_Name") return ok and tostring(n) or tostring(g) end
local sm = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene()")
local list = sm:call("findComponents(System.Type)", sdk.typeof("app.GrappleEventController"))
for _, c in ipairs(coop8_elements(list)) do
    local op, rq = f(c, "<grappleOpponent>k__BackingField"), f(c, "<grappleRequester>k__BackingField")
    if op or rq then
        local r = {}
        for _, d in ipairs(c:get_type_definition():get_fields()) do if not d:is_static() then
            local ok, v = pcall(d.get_data, d, c)
            if type(v) ~= "userdata" and v ~= nil then r[#r + 1] = d:get_name():gsub("<(.-)>k__BackingField", "%1") .. "=" .. tostring(v) end
        end end
        o[#o + 1] = nm(c:call("get_GameObject")) .. " rq=" .. (rq and nm(rq) or "-") .. " op=" .. (op and nm(op) or "-") .. " " .. table.concat(r, ",")
    end
end
return #o == 0 and "no grabs" or table.concat(o, string.char(10))
