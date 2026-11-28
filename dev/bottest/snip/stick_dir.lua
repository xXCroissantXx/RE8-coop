-- stick_dir.lua (dev only): records the vec2 that getCameraStickDirectionVec / getStickDirectionVec return, and
-- while SD.on answers them with (SD.x, SD.y). A vec2 (two floats, 8 bytes) comes back in one register: low 32 bits
-- x, high 32 bits y.
SD = SD or { on = false, x = 0.0, y = -1.0, seen = {} }
local function unpack2(r)
    local v = sdk.to_int64(r)
    local s = string.pack("<i8", v)
    local x, y = string.unpack("<ff", s)
    return x, y
end
local function pack2(x, y)
    local v = string.unpack("<i8", string.pack("<ff", x, y))
    return sdk.to_ptr(v)
end
SD.pack2 = pack2
if not SD.hooked then
    SD.hooked = true
    local td = sdk.find_type_definition("app.Input.InputUpdater")
    for _, nm in ipairs({ "getCameraStickDirectionVec", "getStickDirectionVec" }) do
        local id = nil
        sdk.hook(td:get_method(nm), function(args) id = sdk.to_int64(args[3]) & 0xFFFFFFFF end, function(r)
            local x, y = unpack2(r)
            SD.seen[nm .. " " .. tostring(id)] = string.format("%.2f,%.2f", x, y)
            if SD.on and (SD.only == nil or SD.only == nm) then return pack2(SD.x, SD.y) end
            return r
        end)
    end
end
return "ok"
